{
  config,
  inputs,
  ...
}: let
  nixosModules = config.flake.modules.nixos;
  pCfg = (import inputs.private).protonvpn or {};
in {
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    pkgs,
    vars,
    ...
  }: let
    torrentsDir = "${vars.mediaDir}/torrents";
    webuiPort = 8080;
    torrentingPort = 48921;
    mediaGid = config.users.groups.media.gid;
    hasProtonKey = config.sops.secrets ? "protonvpn/wg-private-key";
    protonEnabled = hasProtonKey && (pCfg.enable or false);

    formatSet = xs:
      if builtins.length xs == 1
      then toString (builtins.head xs)
      else "{ ${lib.concatMapStringsSep ", " toString xs} }";

    qbtAllowedUids = lib.unique (
      [0]
      ++ lib.concatMap (
        u:
          lib.optional (config.users.users ? ${u} && config.users.users.${u}.uid != null) config.users.users.${u}.uid
      ) [
        "traefik"
        "sonarr"
        "radarr"
        "prowlarr"
      ]
    );
  in {
    sops.secrets."protonvpn/wg-private-key".restartUnits = ["container@qbittorrent.service"];

    boot = {
      kernel.sysctl."net.ipv4.conf.all.forwarding" = lib.mkDefault true;
      kernelModules = ["wireguard"];
    };

    systemd.network.networks."10-container-ve-unmanaged" = {
      matchConfig = {
        Kind = "veth";
        Name = "ve-*";
      };
      linkConfig.Unmanaged = "yes";
    };

    networking.nat = {
      enable = true;
      internalInterfaces = ["ve-qbittorrent"];
      forwardPorts = lib.mkIf (!protonEnabled) [
        {
          sourcePort = torrentingPort;
          proto = "tcp";
          destination = "10.200.0.2:${toString torrentingPort}";
        }
        {
          sourcePort = torrentingPort;
          proto = "udp";
          destination = "10.200.0.2:${toString torrentingPort}";
        }
      ];
    };

    # Restrict host-to-qBittorrent WebUI access to Pangolin/Traefik and *arr clients,
    # and prevent the torrent container from ever reaching LAN/private subnets even without VPN.
    networking.nftables.tables.qbittorrent-guard = lib.mkIf config.networking.nftables.enable {
      family = "inet";
      content = ''
        chain output {
          type filter hook output priority filter; policy accept;
          ip daddr 10.200.0.2 ct state new tcp dport ${toString webuiPort} meta skuid ${formatSet qbtAllowedUids} accept
          ip daddr 10.200.0.2 ct state new tcp dport ${toString webuiPort} drop
        }

        chain forward {
          type filter hook forward priority filter; policy accept;
          iifname "ve-qbittorrent" ip daddr 10.0.0.0/8 drop
          iifname "ve-qbittorrent" ip daddr 172.16.0.0/12 drop
          iifname "ve-qbittorrent" ip daddr 192.168.0.0/16 drop
          iifname "ve-qbittorrent" ip daddr 169.254.0.0/16 drop
          iifname "ve-qbittorrent" ip6 daddr fc00::/7 drop
          iifname "ve-qbittorrent" ip6 daddr fe80::/10 drop
        }
      '';
    };

    systemd.services."container@qbittorrent" = {
      after = ["network-online.target"];
      wants = ["network-online.target"];
      unitConfig = {
        RequiresMountsFor = [vars.mediaDir];
        ConditionPathIsMountPoint = vars.mediaDir;
      };
    };

    containers.qbittorrent = {
      autoStart = true;
      privateNetwork = true;
      hostAddress = "10.200.0.1";
      localAddress = "10.200.0.2";
      additionalCapabilities = ["CAP_NET_ADMIN"];

      bindMounts =
        {
          "${torrentsDir}" = {
            hostPath = torrentsDir;
            isReadOnly = false;
          };
        }
        // lib.optionalAttrs protonEnabled {
          "/run/secrets/wg-private-key" = {
            hostPath = config.sops.secrets."protonvpn/wg-private-key".path;
            isReadOnly = true;
          };
        };

      config = {lib, ...}: {
        imports = [
          nixosModules.qbittorrent
          nixosModules.protonvpn
        ];

        nixpkgs.pkgs = pkgs;

        system.stateVersion = config.system.stateVersion;
        time.timeZone = config.time.timeZone;

        networking = {
          nftables.enable = true;
          firewall.enable = lib.mkDefault true;
          useHostResolvConf = lib.mkForce false;
          nameservers = lib.mkDefault [
            "1.1.1.1"
            "9.9.9.9"
          ];
        };

        services.resolved.enable = true;

        users.groups.media.gid = mediaGid;

        protonvpn = lib.mkIf protonEnabled {
          enable = true;
          privateKeyFile = "/run/secrets/wg-private-key";
          inherit (pCfg) endpointIP peerPublicKey;
          portForwarding.enable = true;
        };

        qbittorrent = {
          downloadDir = torrentsDir;
          allowedLocalSubnets = ["10.200.0.1/32"];
        };

        services.qbittorrent = {
          inherit webuiPort;
          torrentingPort = lib.mkIf (!protonEnabled) torrentingPort;
          serverConfig = {
            Application = {
              FileLogger = {
                Age = 1;
                AgeType = 1;
                Backup = true;
                DeleteOld = true;
                Enabled = true;
                MaxSizeBytes = 66560;
              };
              MemoryWorkingSetLimit = 1024;
            };
            AutoRun = {
              enabled = false;
              program = "";
            };
            BitTorrent = {
              Session = {
                AddTorrentStopped = false;
                AlternativeGlobalDLSpeedLimit = 0;
                AlternativeGlobalUPSpeedLimit = 0;
                BTProtocol = "TCP";
                BandwidthSchedulerEnabled = false;
                DHTEnabled = true;
                DisableAutoTMMByDefault = false;
                "DisableAutoTMMTriggers\\CategorySavePathChanged" = false;
                "DisableAutoTMMTriggers\\DefaultSavePathChanged" = false;
                DiskCacheSize = 1024;
                DiskIOReadMode = "EnableOSCache";
                DiskIOWriteMode = "EnableOSCache";
                GlobalDLSpeedLimit = 76800;
                GlobalMaxInactiveSeedingMinutes = -1;
                GlobalMaxRatio = 0;
                GlobalMaxSeedingMinutes = 129600;
                GlobalUPSpeedLimit = 40960;
                IgnoreLimitsOnLAN = true;
                IgnoreSlowTorrentsForQueueing = false;
                IncludeOverheadInLimits = true;
                LSDEnabled = false;
                MaxActiveDownloads = 1;
                MaxActiveTorrents = 10000;
                MaxActiveUploads = 10000;
                MaxConnections = -1;
                MaxConnectionsPerTorrent = -1;
                MaxUploads = -1;
                MaxUploadsPerTorrent = -1;
                PeXEnabled = true;
                Preallocation = true;
                QueueingSystemEnabled = false;
                ShareLimitAction = "Stop";
                SlowTorrentsDownloadRate = 2;
                TempPathEnabled = false;
                UseAlternativeGlobalSpeedLimit = false;
              };
              TrackerEnabled = false;
            };
            Core.AutoDeleteAddedTorrentFile = "IfAdded";
            Network.PortForwardingEnabled = false;
            Preferences = {
              Connection.UPnP = false;
              General.Locale = "en";
              WebUI = {
                Address = "*";
                CSRFProtection = true;
                ClickjackingProtection = true;
                SecureCookie = true;
                HostHeaderValidation = true;
                ServerDomains = "qbit.${vars.domain};10.200.0.2;127.0.0.1;localhost";
              };
            };
            RSS.AutoDownloader.DownloadRepacks = true;
          };
        };
      };
    };
  };
}
