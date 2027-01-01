{inputs, ...}: let
  private = import inputs.private;
in {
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
    nvmeDailySnapshot = {
      hourly = 0;
      daily = 3;
      weekly = 0;
      monthly = 0;
      yearly = 0;
      autosnap = true;
      autoprune = true;
    };
    timeMachineUsers = private.timeMachineUsers or [];
    wgCfg = config.wireguard-server;
    wgActive = wgCfg.enable && wgCfg.peers != [];
    trustedInterfaces = [vars.lanInterface] ++ lib.optional wgActive wgCfg.interfaceName;
    lanDeny = lib.partition (lib.hasInfix ":") (
      config.firewall.isolation.deny ++ config.firewall.isolation.extraDeny
    );
    nfsClientOptions = [
      "rw"
      "sync"
      "no_subtree_check"
      "all_squash"
      "anonuid=1000"
      "anongid=2000"
    ];

    # Detect whether `admin:\n  hashed-password:` exists in secrets/homelab.yaml so
    # sops-nix builds succeed before the break-glass key is added.
    # To enable local-console break-glass login, run `sops secrets/homelab.yaml` and add:
    #   admin:
    #       hashed-password: "<output of mkpasswd -m yescrypt>"
    sopsYamlLines = lib.splitString "\n" (builtins.readFile ../../../secrets/homelab.yaml);
    hasAdminPasswordKey =
      (lib.foldl' (
          acc: line:
            if acc.found
            then acc
            else if line == "admin:"
            then {
              inAdmin = true;
              found = false;
            }
            else if acc.inAdmin && (lib.hasPrefix " " line || lib.hasPrefix "\t" line)
            then {
              inAdmin = true;
              found = lib.hasPrefix "hashed-password:" (lib.trim line);
            }
            else {
              inAdmin = false;
              found = false;
            }
        ) {
          inAdmin = false;
          found = false;
        }
        sopsYamlLines).found;
    useAdminPasswordFile = config.sops.secrets ? "admin/hashed-password";
  in {
    networking.hostName = "homelab";
    system.stateVersion = "26.11";

    boot.tmp = {
      useTmpfs = true;
      tmpfsSize = "25%";
    };

    # - zfs_arc_max: caps ZFS ARC at 48 GiB (out of 125 GiB)
    # - video=1024x768@60: matches a supported DP-3 fallback mode so fb0 isn't cropped/zoomed
    boot.kernelParams = [
      "zfs.zfs_arc_max=${toString (48 * 1024 * 1024 * 1024)}"
      "video=1024x768@60"
    ];

    powerManagement.cpuFreqGovernor = "performance";

    services.logind.settings.Login = {
      HandlePowerKey = "ignore";
      HandlePowerKeyLongPress = "ignore";
    };

    # Enable advise-mode shmem THP (used by JVM game servers with -XX:+UseTransparentHugePages)
    # and enforce setgid + POSIX default ACLs on media/storage so NFS all_squash writes inherit media rwx.
    systemd.tmpfiles.rules = [
      "w /sys/kernel/mm/transparent_hugepage/shmem_enabled - - - - advise"
      "z ${vars.mediaDir} 2775 admin media -"
      "a+ ${vars.mediaDir} - - - - d:g:media:rwx,g:media:rwx"
      "z ${vars.storageDir} 2775 admin media -"
      "a+ ${vars.storageDir} - - - - d:g:media:rwx,g:media:rwx"
    ];

    nix = {
      # Avoid nightly full-store hardlink scans on ZFS (nvme/nix already has ZFS compression).
      optimise.automatic = false;
      registry.nixpkgs.flake = inputs.nixpkgs-stable;
      gc = {
        automatic = true;
        dates = "daily";
        # Generation pruning is handled in nix-gc.preStart; collect all unrooted store paths here.
        options = "";
      };
    };

    systemd.services.nix-gc.preStart = ''
      ${config.nix.package}/bin/nix-env -p /nix/var/nix/profiles/system --delete-generations +4
    '';

    services.postgresql.package = pkgs.postgresql_19;

    systemd.network.netdevs."10-lan-vlan" = {
      netdevConfig = {
        Kind = "vlan";
        Name = vars.lanInterface;
      };
      vlanConfig.Id = vars.lanVlanId;
    };

    systemd.network.networks = {
      "05-lan-physical" = {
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
        address = [
          "${vars.homelabIpv4}/24"
          "${vars.homelabIpv6}/64"
        ];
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
          # Deterministic ::10 host ID in every advertised prefix (including ISP WAN GUA).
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
    # so container veths cannot reach host services over fe80::/10.
    firewall = {
      subnetRules = [
        {
          interfaces = [vars.lanInterface];
          subnets = ["fe80::/10"];
          tcpPorts = config.services.openssh.ports ++ [445];
          udpPorts = [5353];
        }
      ];
      isolation.extraAllow = [
        "${vars.homelabIpv4}/32"
        "${vars.homelabIpv6}/128"
      ];
    };

    networking.nat.externalInterface = vars.lanInterface;

    # Ensure ve-qbittorrent cannot forward to RFC1918/ULA/link-local LAN subnets before
    # networking.nat's unconditional internal-interface forward accept rule runs.
    networking.firewall.extraForwardRules = lib.mkBefore (
      lib.concatStringsSep "\n" (
        map (subnet: "iifname \"ve-qbittorrent\" ip daddr ${subnet} drop") lanDeny.wrong
        ++ map (subnet: "iifname \"ve-qbittorrent\" ip6 daddr ${subnet} drop") lanDeny.right
      )
    );

    users = {
      mutableUsers = false;
      groups.media.gid = 2000;
      users = {
        root.hashedPassword = "!";
        admin = {
          uid = 1000;
          hashedPassword = lib.mkIf (!useAdminPasswordFile) "!";
          hashedPasswordFile = lib.mkIf useAdminPasswordFile config.sops.secrets."admin/hashed-password".path;
          extraGroups = ["media"];
        };
      };
    };

    security.sudo.wheelNeedsPassword = false;

    zfs = {
      hostId = "76aea408";
      poolName = vars.pool;
    };

    fileSystems =
      {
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
        "${vars.backupDir}" = mkZfsMount "backup";
        "${vars.atticDir}" = mkZfsMount "attic";
      }
      // lib.listToAttrs (
        map (user: {
          name = "${vars.timeMachineDir}/${user}";
          value = mkZfsMount "timemachine/${user}";
        })
        timeMachineUsers
      );

    services.sanoid.datasets = {
      "nvme/lib" = nvmeDailySnapshot;
      "nvme/backup" = nvmeDailySnapshot;
      "${vars.pool}/media".use_template = ["media"];
      "${vars.pool}/storage".use_template = ["standard"];
      "${vars.pool}/immich".use_template = ["standard"];
      "${vars.pool}/timemachine" = {
        use_template = ["timemachine"];
        recursive = true;
      };
    };

    nfs-server = {
      allowedInterfaces = [vars.lanInterface];
      exports = {
        media = {
          source = vars.mediaDir;
          clients = [
            {
              host = "192.168.0.100";
              options = nfsClientOptions;
            }
          ];
        };
        storage = {
          source = vars.storageDir;
          clients = [
            {
              host = "192.168.0.100";
              options = nfsClientOptions;
            }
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
        users = timeMachineUsers;
        maxSize = "2T";
      };
    };

    wireguard-server = {
      enable = true;
      externalInterface = vars.lanInterface;
      address6 = vars.wgAddress6;
      listenPort = 51821;
      privateKeyFile = config.sops.secrets."wireguard-server/private-key".path;
      peers = private.wireguardPeers or [];
    };

    podman = {
      externalInterface = vars.lanInterface;
      blockedLanSubnets = lanDeny.wrong;
      blockedLanSubnets6 = lanDeny.right;
    };

    sops = {
      defaultSopsFile = ../../../secrets/homelab.yaml;
      secrets =
        {
          "wireguard-server/private-key".restartUnits = ["systemd-networkd.service"];
        }
        // lib.optionalAttrs hasAdminPasswordKey {
          "admin/hashed-password".neededForUsers = true;
        };
    };
  };
}
