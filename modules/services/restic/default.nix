{
  flake.modules.nixos.restic = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.restic;

    prowlarrDir =
      if config.users.users ? prowlarr
      then config.services.prowlarr.dataDir
      else "/var/lib/private/prowlarr";

    seerrDir =
      if config.users.users ? seerr
      then "/var/lib/seerr"
      else "/var/lib/private/seerr";

    autoPaths =
      lib.optional config.services.jellyfin.enable "/var/lib/jellyfin"
      ++ lib.optional config.services.navidrome.enable "/var/lib/navidrome"
      ++ lib.optional config.services.sonarr.enable "/var/lib/sonarr"
      ++ lib.optional config.services.radarr.enable "/var/lib/radarr"
      ++ lib.optional config.services.bazarr.enable "/var/lib/bazarr"
      ++ lib.optional config.services.prowlarr.enable prowlarrDir
      ++ lib.optional config.services.seerr.enable seerrDir
      ++ lib.optional config.services.home-assistant.enable config.services.home-assistant.configDir
      ++ lib.optional config.services.pangolin.enable config.services.pangolin.dataDir
      ++ lib.optional config.services.pihole-ftl.enable config.services.pihole-ftl.stateDirectory
      ++ lib.optional config.services.samba.enable "/var/lib/samba/private"
      ++ lib.optional (config.pterodactyl-panel.enable or false) config.pterodactyl-panel.dataDir
      ++ lib.optional (config.services.vaultwarden.enable && config.services.vaultwarden.backupDir != null) config.services.vaultwarden.backupDir
      ++ lib.optional config.services.postgresqlBackup.enable config.services.postgresqlBackup.location
      ++ lib.optional config.services.mysqlBackup.enable config.services.mysqlBackup.location
      ++ lib.optional (config.boot.supportedFilesystems.zfs or false) "/etc/zfs/keys";

    autoSqliteDatabases =
      lib.optionalAttrs config.services.jellyfin.enable {
        jellyfin = "/var/lib/jellyfin/data/jellyfin.db";
        jellyfin-library = "/var/lib/jellyfin/data/library.db";
      }
      // lib.optionalAttrs config.services.navidrome.enable {
        navidrome = "/var/lib/navidrome/navidrome.db";
      }
      // lib.optionalAttrs config.services.sonarr.enable {
        sonarr = "${config.services.sonarr.dataDir}/sonarr.db";
      }
      // lib.optionalAttrs config.services.radarr.enable {
        radarr = "${config.services.radarr.dataDir}/radarr.db";
      }
      // lib.optionalAttrs config.services.bazarr.enable {
        bazarr = "${config.services.bazarr.dataDir}/db/bazarr.db";
      }
      // lib.optionalAttrs config.services.prowlarr.enable {
        prowlarr = "${prowlarrDir}/prowlarr.db";
      }
      // lib.optionalAttrs config.services.seerr.enable {
        seerr = "${seerrDir}/db/db.sqlite3";
      }
      // lib.optionalAttrs config.services.home-assistant.enable {
        home-assistant = "${config.services.home-assistant.configDir}/home-assistant_v2.db";
      }
      // lib.optionalAttrs config.services.pangolin.enable {
        pangolin = "${config.services.pangolin.dataDir}/config/db/db.sqlite";
      }
      // lib.optionalAttrs config.services.pihole-ftl.enable {
        pihole-gravity = "${config.services.pihole-ftl.stateDirectory}/gravity.db";
        pihole-ftl = "${config.services.pihole-ftl.stateDirectory}/pihole-FTL.db";
      };

    allSqliteDatabases = autoSqliteDatabases // cfg.sqliteDatabases;

    sqliteBackupScript = ''
      set -euo pipefail
      umask 077
      mkdir -p ${lib.escapeShellArg cfg.sqliteBackupDir}
      snapshot_db() {
        local name="$1" src="$2"
        if [ -f "$src" ]; then
          local dst=${lib.escapeShellArg cfg.sqliteBackupDir}/"$name.sqlite3"
          ${pkgs.sqlite}/bin/sqlite3 -cmd ".timeout 30000" "$src" ".backup '$dst.tmp'"
          mv -f "$dst.tmp" "$dst"
        fi
      }
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (
          name: path: "snapshot_db ${lib.escapeShellArg name} ${lib.escapeShellArg path}"
        )
        allSqliteDatabases
      )}
    '';

    repoSubmodule = lib.types.submodule ({config, ...}: let
      repoCfg = config;
    in {
      options = {
        includeAutoPaths = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Include auto-detected service state paths, restic.paths, and crash-consistent SQLite snapshots in this repo.";
        };

        paths = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Explicit paths backed up by this repo.";
        };

        exclude = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = cfg.exclude;
          defaultText = lib.literalExpression "config.restic.exclude";
          description = "Exclusion patterns applied to this repo.";
        };

        extraExclude = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Additional exclusion patterns appended for this repo.";
        };

        pruneOpts = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = cfg.pruneOpts;
          defaultText = lib.literalExpression "config.restic.pruneOpts";
          description = "Retention policy flags passed to `restic forget --prune`.";
        };

        requiresMountsFor = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Source mountpoints that must be mounted before any backend job for this repo runs.";
        };

        local = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = repoCfg.local.repository != null && repoCfg.local.passwordFile != null;
            defaultText = lib.literalExpression "local.repository != null && local.passwordFile != null";
            description = "Enable the local filesystem Restic target for this repo.";
          };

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
            description = "Additional paths included only in this repo's local backup.";
          };

          requiresMountsFor = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            description = "Target mountpoints that must be mounted before this local backup runs.";
          };

          checkOpts = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "--with-cache"
              "--read-data-subset=1%"
            ];
            description = "Flags passed to `restic check` after each local backup (empty list disables checks).";
          };

          timerConfig = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = {
              OnCalendar = "02:00";
              RandomizedDelaySec = "15m";
              Persistent = true;
            };
            description = "systemd timerConfig for this repo's local backup.";
          };
        };

        r2 = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = repoCfg.r2.passwordFile != null && repoCfg.r2.environmentFile != null;
            defaultText = lib.literalExpression "r2.passwordFile != null && r2.environmentFile != null";
            description = "Enable the Cloudflare R2 S3-compatible Restic target for this repo.";
          };

          repository = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "s3:https://<account-id>.r2.cloudflarestorage.com/<bucket>";
            description = "Optional Cloudflare R2 repository URL (omit when RESTIC_REPOSITORY is provided via environmentFile or repositoryFile).";
          };

          repositoryFile = lib.mkOption {
            type = lib.types.nullOr lib.types.externalPath;
            default = null;
            description = "Optional file containing the R2 repository URL.";
          };

          passwordFile = lib.mkOption {
            type = lib.types.nullOr lib.types.externalPath;
            default = null;
            description = "Path to the Restic repository password file (sops-nix compatible).";
          };

          environmentFile = lib.mkOption {
            type = lib.types.nullOr lib.types.externalPath;
            default = null;
            description = "Environment file containing AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY (and optionally RESTIC_REPOSITORY) for Cloudflare R2.";
          };

          extraPaths = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            description = "Additional paths included only in this repo's R2 backup.";
          };

          requiresMountsFor = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            description = "Mountpoints that must be mounted before this R2 backup runs.";
          };

          checkOpts = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "--with-cache"
            ];
            description = "Flags passed to `restic check` after each R2 backup (metadata-only by default to avoid excess S3 reads).";
          };

          limitUpload = lib.mkOption {
            type = lib.types.nullOr lib.types.ints.positive;
            default = null;
            example = 61035;
            description = "Optional maximum upload rate in KiB/s passed via `--limit-upload`.";
          };

          timerConfig = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = {
              OnCalendar = "03:00";
              RandomizedDelaySec = "30m";
              Persistent = true;
            };
            description = "systemd timerConfig for this repo's R2 backup.";
          };
        };
      };
    });

    mkBackupJob = repo: backend: extraAttrs: let
      basePaths =
        (lib.optionals repo.includeAutoPaths (autoPaths ++ cfg.paths ++ [cfg.sqliteBackupDir]))
        ++ repo.paths
        ++ backend.extraPaths;
    in
      {
        initialize = true;
        passwordFile = toString backend.passwordFile;
        paths = lib.unique basePaths;
        exclude = lib.unique (repo.exclude ++ repo.extraExclude);
        pruneOpts = repo.pruneOpts;
        checkOpts = backend.checkOpts;
        timerConfig = backend.timerConfig;
      }
      // lib.optionalAttrs repo.includeAutoPaths {
        backupPrepareCommand = sqliteBackupScript;
      }
      // extraAttrs;

    mkBackupService = repo: backend: let
      mountPaths = lib.unique (repo.requiresMountsFor ++ backend.requiresMountsFor);
      mntGuards = builtins.filter (lib.hasPrefix "/mnt/") mountPaths;
    in {
      unitConfig =
        lib.optionalAttrs (mountPaths != []) {
          RequiresMountsFor = mountPaths;
        }
        // lib.optionalAttrs (mntGuards != []) {
          ConditionPathIsMountPoint = mntGuards;
        };
    };

    repoBackups =
      lib.concatMapAttrs (
        name: repo:
          lib.optionalAttrs repo.local.enable {
            "${name}-local" = mkBackupJob repo repo.local {
              repository = repo.local.repository;
            };
          }
          // lib.optionalAttrs repo.r2.enable {
            "${name}-r2" = mkBackupJob repo repo.r2 (
              {
                environmentFile = toString repo.r2.environmentFile;
              }
              // lib.optionalAttrs (repo.r2.repository != null) {
                repository = repo.r2.repository;
              }
              // lib.optionalAttrs (repo.r2.repositoryFile != null) {
                repositoryFile = repo.r2.repositoryFile;
              }
              // lib.optionalAttrs (repo.r2.limitUpload != null) {
                extraBackupArgs = ["--limit-upload" (toString repo.r2.limitUpload)];
              }
            );
          }
      )
      cfg.repos;

    repoServices =
      lib.concatMapAttrs (
        name: repo:
          lib.optionalAttrs repo.local.enable {
            "restic-backups-${name}-local" = mkBackupService repo repo.local;
          }
          // lib.optionalAttrs repo.r2.enable {
            "restic-backups-${name}-r2" = mkBackupService repo repo.r2;
          }
      )
      cfg.repos;
  in {
    key = "flake.modules.nixos.restic";

    options.restic = {
      paths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Extra paths backed up by all Restic repos with includeAutoPaths = true.";
      };

      exclude = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "/var/lib/jellyfin/cache"
          "/var/lib/jellyfin/transcodes"
          "/var/lib/pterodactyl/volumes"
          "/var/lib/pterodactyl/backups"
          "/var/lib/pterodactyl/archives"
          "/var/lib/pterodactyl/daemon"
          "/var/lib/pterodactyl/cache"
          "/var/lib/pterodactyl/storage/framework/views"
          "**/thumbs"
          "**/encoded-video"
          "*.log"
          "*.tmp"
        ];
        description = "Default exclusion patterns applied to Restic repos.";
      };

      pruneOpts = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 6"
        ];
        description = "Default retention policy flags passed to `restic forget --prune`.";
      };

      sqliteBackupDir = lib.mkOption {
        type = lib.types.str;
        default = "/var/backup/sqlite";
        description = "Directory where live SQLite databases are snapshotted via `sqlite3 .backup` before state backups run.";
      };

      sqliteDatabases = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {};
        description = "Extra live SQLite databases (snapshotName -> path) snapshotted into sqliteBackupDir before state backups run.";
      };

      repos = lib.mkOption {
        type = lib.types.attrsOf repoSubmodule;
        default = {};
        description = "Named Restic backup sets (e.g. homelab, immich), each targeting local and/or Cloudflare R2 repositories.";
      };
    };

    config = {
      environment.systemPackages = [pkgs.restic];

      # Dump PostgreSQL and MariaDB/MySQL databases at 01:15 daily before Restic runs.
      services.postgresqlBackup = lib.mkIf config.services.postgresql.enable {
        enable = lib.mkDefault true;
        compression = lib.mkDefault "none";
      };

      services.mysqlBackup = lib.mkIf (config.services.mysql.enable && config.services.mysqlBackup.databases != []) {
        enable = lib.mkDefault true;
        compressionAlg = lib.mkDefault "zstd";
        singleTransaction = lib.mkDefault true;
      };

      services.restic.backups = repoBackups;
      systemd.services = repoServices;
    };
  };
}
