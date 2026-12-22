{
  flake.modules.nixos.restic = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.restic;

    localEnabled = cfg.local.repository != null && cfg.local.passwordFile != null;
    r2Enabled = cfg.r2.repository != null && cfg.r2.passwordFile != null && cfg.r2.environmentFile != null;

    autoPaths =
      lib.optional config.services.jellyfin.enable "/var/lib/jellyfin"
      ++ lib.optional config.services.navidrome.enable "/var/lib/navidrome"
      ++ lib.optional config.services.sonarr.enable "/var/lib/sonarr"
      ++ lib.optional config.services.radarr.enable "/var/lib/radarr"
      ++ lib.optional config.services.bazarr.enable "/var/lib/bazarr"
      ++ lib.optional config.services.prowlarr.enable "/var/lib/prowlarr"
      ++ lib.optional config.services.seerr.enable "/var/lib/private/seerr"
      ++ lib.optional config.services.home-assistant.enable config.services.home-assistant.configDir
      ++ lib.optional config.services.pangolin.enable config.services.pangolin.dataDir
      ++ lib.optional (config.pterodactyl-panel.enable or false) config.pterodactyl-panel.dataDir
      ++ lib.optional (config.services.vaultwarden.enable && config.services.vaultwarden.backupDir != null) config.services.vaultwarden.backupDir
      ++ lib.optional config.services.postgresqlBackup.enable config.services.postgresqlBackup.location
      ++ lib.optional config.services.mysqlBackup.enable config.services.mysqlBackup.location
      ++ lib.optional (config.boot.supportedFilesystems.zfs or false) "/etc/zfs/keys";

    commonPaths = lib.unique (autoPaths ++ cfg.paths);
  in {
    key = "flake.modules.nixos.restic";

    options.restic = {
      paths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Extra paths backed up by all enabled Restic jobs (in addition to auto-detected service state directories).";
      };

      exclude = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "/var/lib/jellyfin/cache"
          "/var/lib/jellyfin/transcodes"
          "**/thumbs"
          "**/encoded-video"
          "*.log"
          "*.tmp"
        ];
        description = "Exclusion patterns passed to all enabled Restic jobs.";
      };

      pruneOpts = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 6"
        ];
        description = "Retention policy flags passed to `restic forget --prune`.";
      };

      local = {
        repository = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "/mnt/NAS/backup/homelab";
          description = "Local filesystem path for the Restic repository.";
        };

        passwordFile = lib.mkOption {
          type = lib.types.nullOr lib.types.externalPath;
          default = null;
          description = "Path to the Restic repository password file (sops-nix compatible).";
        };

        extraPaths = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Additional paths included only in the local Restic backup.";
        };

        requiresMountsFor = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Mountpoints that must be mounted before `restic-backups-local.service` runs.";
        };
      };

      r2 = {
        repository = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "s3:https://<account-id>.r2.cloudflarestorage.com/<bucket>";
          description = "Cloudflare R2 S3-compatible Restic repository URL.";
        };

        passwordFile = lib.mkOption {
          type = lib.types.nullOr lib.types.externalPath;
          default = null;
          description = "Path to the Restic repository password file (sops-nix compatible).";
        };

        environmentFile = lib.mkOption {
          type = lib.types.nullOr lib.types.externalPath;
          default = null;
          description = "Environment file containing AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY for Cloudflare R2.";
        };

        extraPaths = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Additional paths included only in the Cloudflare R2 backup (e.g. /mnt/NAS/immich).";
        };

        requiresMountsFor = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Mountpoints that must be mounted before `restic-backups-r2.service` runs.";
        };
      };
    };

    config = {
      environment.systemPackages = [pkgs.restic];

      # Dump PostgreSQL and MariaDB/MySQL databases at 01:15 daily before Restic runs.
      services.postgresqlBackup = lib.mkIf config.services.postgresql.enable {
        enable = lib.mkDefault true;
        compression = lib.mkDefault "zstd";
      };

      services.mysqlBackup = lib.mkIf (config.services.mysql.enable && config.services.mysqlBackup.databases != []) {
        enable = lib.mkDefault true;
        compressionAlg = lib.mkDefault "zstd";
        singleTransaction = lib.mkDefault true;
      };

      services.restic.backups = {
        local = lib.mkIf localEnabled {
          initialize = true;
          repository = cfg.local.repository;
          passwordFile = toString cfg.local.passwordFile;
          paths = lib.unique (commonPaths ++ cfg.local.extraPaths);
          exclude = cfg.exclude;
          pruneOpts = cfg.pruneOpts;
          timerConfig = {
            OnCalendar = "02:00";
            RandomizedDelaySec = "15m";
            Persistent = true;
          };
        };

        r2 = lib.mkIf r2Enabled {
          initialize = true;
          repository = cfg.r2.repository;
          passwordFile = toString cfg.r2.passwordFile;
          environmentFile = toString cfg.r2.environmentFile;
          paths = lib.unique (commonPaths ++ cfg.r2.extraPaths);
          exclude = cfg.exclude;
          pruneOpts = cfg.pruneOpts;
          timerConfig = {
            OnCalendar = "03:00";
            RandomizedDelaySec = "30m";
            Persistent = true;
          };
        };
      };

      systemd.services = {
        restic-backups-local.unitConfig.RequiresMountsFor =
          lib.mkIf (localEnabled && cfg.local.requiresMountsFor != []) cfg.local.requiresMountsFor;

        restic-backups-r2.unitConfig.RequiresMountsFor =
          lib.mkIf (r2Enabled && cfg.r2.requiresMountsFor != []) cfg.r2.requiresMountsFor;
      };
    };
  };
}
