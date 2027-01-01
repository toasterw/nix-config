{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    vars,
    ...
  }: let
    hasSecret = name: config.sops.secrets ? ${name};
    wgCfg = config.wireguard-server;
    trustedInterfaces =
      [vars.lanInterface]
      ++ lib.optional (wgCfg.enable && wgCfg.peers != []) wgCfg.interfaceName;
    iifPrefix =
      if builtins.length trustedInterfaces == 1
      then ''iifname "${builtins.head trustedInterfaces}" ''
      else "iifname { ${lib.concatMapStringsSep ", " (i: ''"${i}"'') trustedInterfaces} } ";
    gamePorts = [
      7777
      8804
      8805
      8888
      24454
      25565
      25566
      25567
      25568
      30000
    ];
    gamePortSet = "{ ${lib.concatMapStringsSep ", " toString gamePorts} }";
    resticHomelabPasswordSecret =
      if hasSecret "restic/homelab-password"
      then "restic/homelab-password"
      else "restic/password";
    resticImmichPasswordSecret =
      if hasSecret "restic/immich-password"
      then "restic/immich-password"
      else "restic/password";
  in {
    sops.secrets = {
      "attic/env".restartUnits = ["atticd.service"];
      "attic/push-token" = {};
      "attic/deploy-key" = {};
      "attic/private-deploy-key" = {};
      "pterodactyl/app-key".restartUnits = ["pterodactyl-env.service" "phpfpm-pterodactyl.service" "pteroq.service"];
      "pterodactyl/s3-env".restartUnits = ["pterodactyl-env.service" "phpfpm-pterodactyl.service" "pteroq.service"];
      "restic/homelab-password" = {};
      "restic/homelab-r2-env" = {};
      "restic/immich-password" = {};
      "restic/immich-r2-env" = {};
      "vaultwarden/env".restartUnits = ["vaultwarden.service"];
      "wings/token".restartUnits = ["wings.service"];
    };

    services.vaultwarden = {
      config.DOMAIN = "https://bitwarden.${vars.domain}";
      environmentFile = config.sops.secrets."vaultwarden/env".path;
    };

    pterodactyl-panel = {
      appUrl = "https://panel.${vars.domain}";
      appKeyFile = config.sops.secrets."pterodactyl/app-key".path;
      extraEnvironmentFile = config.sops.secrets."pterodactyl/s3-env".path;
      extraEnvironment = {
        APP_TIMEZONE = config.time.timeZone or "Pacific/Auckland";
        TRUSTED_PROXIES = "127.0.0.1";
        BACKUP_PRESIGNED_URL_LIFESPAN = "120";
      };
    };

    wings = {
      allowedInterfaces = trustedInterfaces;
      settings = {
        debug = false;
        uuid = "2f0c966f-c174-461c-bf35-523bfdab4bcf";
        token_id = "vm1sP8y3OV3F2zJp";
        token._secret = config.sops.secrets."wings/token".path;
        api = {
          host = "127.0.0.1";
          port = 8080;
          ssl.enabled = false;
          upload_limit = 100;
        };
        system = {
          data = "/var/lib/pterodactyl/volumes";
          sftp.bind_port = 2022;
        };
        # Avoid overlapping with Docker's auto-allocated 172.18.0.0/16 (used by tracearr-net).
        docker.network.interfaces = {
          v4 = {
            subnet = "172.28.0.0/16";
            gateway = "172.28.0.1";
          };
          v6 = {
            subnet = "fdba:17c8:6c94::/64";
            gateway = "fdba:17c8:6c94::1011";
          };
        };
        allowed_mounts = [];
        remote = "https://panel.${vars.domain}";
      };
    };

    systemd.services.wings = {
      after = ["traefik.service" "nginx.service" "phpfpm-pterodactyl.service"];
    };

    # Scope game server ports to trusted host interfaces so untrusted container bridges cannot probe them.
    networking.firewall.extraInputRules = ''
      ${iifPrefix}tcp dport ${gamePortSet} accept
      ${iifPrefix}udp dport ${gamePortSet} accept
    '';

    services.atticd = {
      environmentFile = config.sops.secrets."attic/env".path;
      settings = {
        compression = {
          type = "zstd";
          level = 1;
        };
        # Disable FastCDC chunking so each NAR is a single sequential file on the NAS HDD pool.
        chunking = {
          nar-size-threshold = 0;
          min-size = 16384;
          avg-size = 65536;
          max-size = 262144;
        };
        storage = {
          type = "local";
          path = vars.atticDir;
        };
      };
    };

    attic = {
      allowedCPUs = vars.ccd1Cpus;
      prebuild = {
        cache = "homelab";
        dates = "10:00";
        emulateAarch64 = false;
        cores = 6;
        pushJobs = 4;
        ignoreUpstreamCacheFilter = true;
        targets = [
          "nixosConfigurations.nixos.config.system.build.toplevel"
          "nixosConfigurations.homelab.config.system.build.toplevel"
        ];
        substituteTargets = [
          "nixosConfigurations.asahi.config.system.build.toplevel"
        ];
        tokenFile = config.sops.secrets."attic/push-token".path;
        autoUpdate = {
          repo = "git@github.com:toasterw/nix-config.git";
          branch = "main";
          authorEmail = "attic@${vars.domain}";
          sshKeyFile = config.sops.secrets."attic/deploy-key".path;
          privateRepo = "toasterw/nix-private";
          privateRepoSshKeyFile = lib.mkIf (hasSecret "attic/private-deploy-key") config.sops.secrets."attic/private-deploy-key".path;
        };
      };
    };

    restic = {
      paths = [
        "/var/lib/nixos-containers/qbittorrent/var/lib/qBittorrent"
      ];
      repos = {
        homelab = {
          includeAutoPaths = true;
          local = lib.mkIf (hasSecret resticHomelabPasswordSecret) {
            repository = "${vars.backupDir}/homelab";
            passwordFile = config.sops.secrets.${resticHomelabPasswordSecret}.path;
            requiresMountsFor = [vars.backupDir];
            timerConfig = {
              OnCalendar = "02:00";
              RandomizedDelaySec = "15m";
              Persistent = true;
            };
          };
          r2 = lib.mkIf (hasSecret resticHomelabPasswordSecret && hasSecret "restic/homelab-r2-env") {
            passwordFile = config.sops.secrets.${resticHomelabPasswordSecret}.path;
            environmentFile = config.sops.secrets."restic/homelab-r2-env".path;
            limitUpload = 40000;
            timerConfig = {
              OnCalendar = "03:00";
              RandomizedDelaySec = "30m";
              Persistent = true;
            };
          };
        };

        immich = {
          paths = [vars.immichDir];
          requiresMountsFor = [vars.immichDir];
          local = lib.mkIf (hasSecret resticImmichPasswordSecret) {
            repository = "${vars.backupDir}/immich";
            passwordFile = config.sops.secrets.${resticImmichPasswordSecret}.path;
            requiresMountsFor = [vars.backupDir];
            timerConfig = {
              OnCalendar = "02:30";
              RandomizedDelaySec = "15m";
              Persistent = true;
            };
          };
          r2 = lib.mkIf (hasSecret resticImmichPasswordSecret && hasSecret "restic/immich-r2-env") {
            passwordFile = config.sops.secrets.${resticImmichPasswordSecret}.path;
            environmentFile = config.sops.secrets."restic/immich-r2-env".path;
            limitUpload = 40000;
            timerConfig = {
              OnCalendar = "03:30";
              RandomizedDelaySec = "30m";
              Persistent = true;
            };
          };
        };
      };
    };

    firewall.isolatedServices = {
      vaultwarden = [];
      atticd = [];
      phpfpm-pterodactyl = [];
      pteroq = [];
      pterodactyl-scheduler = [];
      pterodactyl-migrate = [];
    };
  };
}
