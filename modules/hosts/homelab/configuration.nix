{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    pkgs,
    vars,
    ...
  }: let
    mkZfsMount = dataset: {
      device = "${vars.pool}/${dataset}";
      fsType = "zfs";
      options = ["nofail"];
    };
    wgCfg = config.wireguard-server;
    trustedInterfaces = [vars.lanInterface] ++ lib.optional wgCfg.enable wgCfg.interfaceName;
  in {
    networking.hostName = "homelab";
    system.stateVersion = "26.11";

    boot.tmp.useTmpfs = true;

    # - zfs_arc_max: caps ZFS ARC at 48 GiB (out of 125 GiB)
    # - video=1024x768@60: matches a supported DP-3 fallback mode so fb0 isn't cropped/zoomed
    boot.kernelParams = [
      "zfs.zfs_arc_max=${toString (48 * 1024 * 1024 * 1024)}"
      "video=1024x768@60"
    ];

    # Enable advise-mode shmem THP (used by JVM game servers with -XX:+UseTransparentHugePages).
    systemd.tmpfiles.rules = [
      "w /sys/kernel/mm/transparent_hugepage/shmem_enabled - - - - advise"
    ];

    # Avoid nightly full-store hardlink scans on ZFS (nvme/nix already has ZFS compression).
    nix.optimise.automatic = lib.mkForce false;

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
        address = ["${vars.homelabIpv4}/24"];
        routes = [
          {
            Gateway = "192.168.2.1";
          }
        ];
        dns = [
          "1.1.1.1"
          "9.9.9.9"
          "2606:4700:4700::1111"
          "2620:fe::fe"
        ];
        networkConfig = {
          IPv6AcceptRA = true;
          IPv6PrivacyExtensions = false;
        };
        ipv6AcceptRAConfig = {
          # Deterministic ::10 host ID in every advertised prefix (both ULA and ISP GUA).
          Token = "static:::10";
          # Never inherit the router's RA DNS (which points to Pi-hole on this host).
          UseDNS = false;
        };
      };
    };

    openssh = {
      allowedSubnets = vars.trustedSubnets;
      allowedInterfaces = trustedInterfaces;
    };

    # Allow IPv6 link-local SSH, SMB, and mDNS strictly on the LAN VLAN interface
    # so Docker/container veths cannot reach host services over fe80::/10.
    firewall = {
      subnetRules = [
        {
          interfaces = [vars.lanInterface];
          subnets = ["fe80::/10"];
          tcpPorts = config.services.openssh.ports ++ [445];
          udpPorts = [5353];
        }
      ];
      isolation = {
        defaultAllow = [
          "127.0.0.0/8"
          "::1/128"
          "${vars.homelabIpv4}/32"
          "${vars.homelabIpv6}/128"
        ];
        deny = [
          "10.0.0.0/8"
          "172.16.0.0/12"
          "192.168.0.0/16"
          "169.254.0.0/16"
          "fc00::/7"
          "fe80::/10"
          vars.guaPrefix
        ];
      };
    };

    networking.nat.externalInterface = vars.lanInterface;

    users = {
      mutableUsers = false;
      groups.media.gid = 2000;
      users = {
        root.hashedPassword = "!";
        admin = {
          hashedPassword = "!";
          extraGroups = ["media"];
        };
      };
    };

    security.sudo.wheelNeedsPassword = false;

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
      "/var/backup" = {
        device = "nvme/backup";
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
      allowedInterfaces = trustedInterfaces;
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
      allowedSubnets = vars.trustedSubnets;
      allowedInterfaces = trustedInterfaces;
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
      address6 = vars.wgAddress6;
      listenPort = 51821;
      privateKeyFile = config.sops.secrets."wireguard-server/private-key".path;
      trustInterface = false;
    };

    podman = {
      externalInterface = vars.lanInterface;
      blockedLanSubnets = [
        "10.0.0.0/8"
        "172.16.0.0/12"
        "192.168.0.0/16"
        "169.254.0.0/16"
      ];
      blockedLanSubnets6 = [
        "fc00::/7"
        "fe80::/10"
        vars.guaPrefix
      ];
      trustedForwardInterfaces =
        ["ve-qbittorrent"]
        ++ lib.optional wgCfg.enable wgCfg.interfaceName;
      trustedForwardInterfaces6 = lib.optional (wgCfg.enable && wgCfg.address6 != null) wgCfg.interfaceName;
    };

    sops = {
      defaultSopsFile = ../../../secrets/homelab.yaml;
      secrets."wireguard-server/private-key".restartUnits = ["systemd-networkd.service"];
    };
  };
}
