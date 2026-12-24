{config, ...}: let
  nixosModules = config.flake.modules.nixos;
in {
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    pkgs,
    utils,
    vars,
    ...
  }: let
    torrentsDir = "${vars.mediaDir}/torrents";
    torrentingPort = 48921;
    mediaMountUnit = "${utils.escapeSystemdPath vars.mediaDir}.mount";
    mediaGid = config.users.groups.media.gid;
    hasProtonKey = config.sops.secrets ? "protonvpn/wg-private-key";
  in {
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
      forwardPorts = lib.mkIf (!hasProtonKey) [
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

    systemd.services."container@qbittorrent" = {
      requires = [mediaMountUnit];
      after = [
        mediaMountUnit
        "network-online.target"
      ];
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
        // lib.optionalAttrs hasProtonKey {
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

        qbittorrent = {
          mediaGroup = "media";
          downloadDir = torrentsDir;
          torrentingPort = lib.mkIf (!hasProtonKey) torrentingPort;
          allowedLocalSubnets = ["10.200.0.1/32"];
        };

        services.qbittorrent.serverConfig = {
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
              DiskIOReadMode = "DisableOSCache";
              DiskIOWriteMode = "WriteThrough";
              GlobalDLSpeedLimit = 76800;
              GlobalMaxInactiveSeedingMinutes = -1;
              GlobalMaxRatio = 0;
              GlobalMaxSeedingMinutes = 129600;
              GlobalUPSpeedLimit = 40960;
              IgnoreLimitsOnLAN = true;
              IgnoreSlowTorrentsForQueueing = false;
              IncludeOverheadInLimits = true;
              LSDEnabled = true;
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
              ServerDomains = "qbit.${vars.domain}, 10.200.0.2, 127.0.0.1, localhost";
            };
          };
          RSS.AutoDownloader.DownloadRepacks = true;
        };
      };
    };
  };
}
