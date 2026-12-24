{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    vars,
    ...
  }: let
    hasSecret = name: config.sops.secrets ? ${name};
    gamePorts = [
      7777
      8804
      8805
      8888
      24454
      25565
      25566
      25567
      30000
    ];
  in {
    sops.secrets = {
      "attic/env".restartUnits = ["atticd.service"];
      "attic/push-token" = {};
      "attic/deploy-key" = {};
      "pterodactyl/app-key".restartUnits = ["pterodactyl-env.service" "phpfpm-pterodactyl.service" "pteroq.service"];
      "pterodactyl/s3-env".restartUnits = ["pterodactyl-env.service" "phpfpm-pterodactyl.service" "pteroq.service"];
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
      openApiFirewall = false;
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
      after = ["traefik.service" "nginx.service" "zfs-mount.service"];
    };

    networking.firewall = {
      allowedTCPPorts = gamePorts;
      allowedUDPPorts = gamePorts;
    };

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
        dates = "10:00";
        cores = 6;
        pushJobs = 4;
        targets = [
          "nixosConfigurations.nixos.config.system.build.toplevel"
          "nixosConfigurations.asahi.config.system.build.toplevel"
          "nixosConfigurations.homelab.config.system.build.toplevel"
        ];
        tokenFile = config.sops.secrets."attic/push-token".path;
        autoUpdate = {
          branch = "main";
          sshKeyFile = config.sops.secrets."attic/deploy-key".path;
        };
      };
    };

    restic = {
      paths = [
        "/var/lib/nixos-containers/qbittorrent/var/lib/qBittorrent"
      ];
      local = lib.mkIf (hasSecret "restic/password") {
        repository = "${vars.backupDir}/homelab";
        passwordFile = config.sops.secrets."restic/password".path;
        requiresMountsFor = [vars.backupDir];
      };
    };

    firewall.isolatedServices = {
      vaultwarden = [];
      atticd = [];
      phpfpm-pterodactyl = [];
      pteroq = [];
    };
  };
}
