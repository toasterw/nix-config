let
  vars = import ./_vars.nix;
in {
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    pkgs,
    ...
  }: let
    mkZfsMount = dataset: {
      device = "${vars.pool}/${dataset}";
      fsType = "zfs";
      options = ["nofail"];
    };
    wgCfg = config.wireguard-server;
  in {
    networking.hostName = "homelab";
    system.stateVersion = "26.11";

    services.postgresql.package = pkgs.postgresql_19;

    systemd.network.netdevs."10-lan-vlan" = lib.mkIf (vars.lanVlanId != null) {
      netdevConfig = {
        Kind = "vlan";
        Name = vars.lanInterface;
      };
      vlanConfig.Id = vars.lanVlanId;
    };

    systemd.network.networks = {
      "05-lan-physical" = lib.mkIf (vars.lanVlanId != null) {
        matchConfig.Name = vars.physicalInterface;
        vlan = [vars.lanInterface];
        networkConfig = {
          DHCP = "no";
          LinkLocalAddressing = "no";
          IPv6AcceptRA = false;
        };
        linkConfig.RequiredForOnline = "no";
      };

      "10-lan" = {
        matchConfig.Name = vars.lanInterface;
        address = ["192.168.2.10/24"];
        routes = [
          {
            Gateway = "192.168.2.1";
          }
        ];
        dns = [
          "1.1.1.1"
          "9.9.9.9"
        ];
      };
    };

    openssh.allowedSubnets = vars.trustedSubnets ++ ["fe80::/10"];

    networking.nat.externalInterface = vars.lanInterface;

    users.groups.media.gid = 2000;
    users.users.admin.extraGroups = ["media"];

    zfs = {
      hostId = "76aea408";
      poolName = vars.pool;
    };

    boot.zfs.requestEncryptionCredentials = ["${vars.pool}/immich"];

    fileSystems = {
      "/var/lib" = {
        device = "nvme/lib";
        fsType = "zfs";
        neededForBoot = true;
      };
      "/var/cache" = {
        device = "nvme/cache";
        fsType = "zfs";
      };
      "${vars.mediaDir}" = mkZfsMount "media";
      "${vars.storageDir}" = mkZfsMount "storage";
      "${vars.immichDir}" = mkZfsMount "immich";
      "${vars.timeMachineDir}" = mkZfsMount "timemachine";
      "${vars.timeMachineDir}/tmuser2" = mkZfsMount "timemachine/tmuser2";
      "${vars.timeMachineDir}/macbook" = mkZfsMount "timemachine/macbook";
      "${vars.timeMachineDir}/tmuser1" = mkZfsMount "timemachine/tmuser1";
      "${vars.backupDir}" = mkZfsMount "backup";
      "${vars.atticDir}" = mkZfsMount "attic";
    };

    services.sanoid.datasets = {
      "nvme/lib" = {
        hourly = 0;
        daily = 3;
        weekly = 0;
        monthly = 0;
        yearly = 0;
        autosnap = true;
        autoprune = true;
      };
      "${vars.pool}/media".use_template = ["media"];
      "${vars.pool}/storage".use_template = ["standard"];
      "${vars.pool}/immich".use_template = ["standard"];
      "${vars.pool}/timemachine" = {
        use_template = ["timemachine"];
        recursive = true;
      };
    };

    nfs-server = {
      exports = {
        media = {
          source = vars.mediaDir;
          clients = [
            {host = "192.168.0.100";}
          ];
        };
        storage = {
          source = vars.storageDir;
          clients = [
            {host = "192.168.0.100";}
          ];
        };
      };
    };

    samba = {
      allowedSubnets = vars.trustedSubnets ++ ["fe80::/10"];
      timeMachine = {
        enable = true;
        shareName = "timemachine";
        path = vars.timeMachineDir;
        users = [
          "tmuser2"
          "macbook"
          "tmuser1"
        ];
        maxSize = "2T";
      };
    };

    wireguard-server = {
      enable = true;
      externalInterface = vars.lanInterface;
      listenPort = 51821;
      privateKeyFile = config.sops.secrets."wireguard-server/private-key".path;
      trustInterface = true;
    };

    docker = {
      trustedForwardInterfaces =
        ["ve-qbittorrent"]
        ++ lib.optional wgCfg.enable wgCfg.interfaceName;
      trustedForwardInterfaces6 = lib.optional (wgCfg.enable && wgCfg.address6 != null) wgCfg.interfaceName;
    };

    sops = {
      defaultSopsFile = ../../../secrets/homelab.yaml;
      secrets = {
        "acme/env".restartUnits = ["traefik.service"];
        "attic/env".restartUnits = ["atticd.service"];
        "attic/push-token" = {};
        "bazarr/api-key".restartUnits = ["bazarr.service"];
        "bazarr/flask-secret".restartUnits = ["bazarr.service"];
        "pangolin/env".restartUnits = ["pangolin.service" "gerbil.service"];
        "prowlarr/env".restartUnits = ["prowlarr.service"];
        "radarr/api-key".restartUnits = ["bazarr.service"];
        "radarr/env".restartUnits = ["radarr.service"];
        "sonarr/api-key".restartUnits = ["bazarr.service"];
        "sonarr/env".restartUnits = ["sonarr.service"];
        "vaultwarden/env".restartUnits = ["vaultwarden.service"];
        "wireguard-server/private-key".restartUnits = ["systemd-networkd.service"];
      };
    };
  };
}
