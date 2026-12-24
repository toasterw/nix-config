{
  flake.modules.nixos.qbittorrent = {
    lib,
    pkgs,
    config,
    options,
    ...
  }: let
    cfg = config.qbittorrent;
    hasProtonVpnModule = options ? protonvpn;
    protonVpnEnabled = hasProtonVpnModule && config.protonvpn.enable;
    qbtPortSyncEnabled =
      protonVpnEnabled
      && config.protonvpn.portForwarding.enable
      && config.protonvpn.portForwarding.qbittorrentSync.enable;

    syncPortScript = pkgs.writeShellScript "qbittorrent-sync-port" ''
      wg_unit=${lib.escapeShellArg "wg-quick-${config.protonvpn.interfaceName}.service"}
      if ${pkgs.systemd}/bin/systemctl is-active --quiet "$wg_unit"; then
        exec ${pkgs.systemd}/bin/systemctl start --no-block protonvpn-port-forward.service
      fi
    '';

    effectiveVpnInterface =
      if cfg.vpnInterface != null
      then cfg.vpnInterface
      else if protonVpnEnabled
      then config.protonvpn.interfaceName
      else null;

    effectiveBindToUnit =
      if cfg.bindToUnit != null
      then cfg.bindToUnit
      else if protonVpnEnabled
      then "wg-quick-${config.protonvpn.interfaceName}.service"
      else null;
  in {
    key = "flake.modules.nixos.qbittorrent";

    options.qbittorrent = {
      mediaGroup = lib.mkOption {
        type = lib.types.str;
        default = "media";
        description = "Group under which qBittorrent runs for shared hardlink access.";
      };

      webuiPort = lib.mkOption {
        type = lib.types.port;
        default = 8080;
        description = "Port for the qBittorrent WebUI.";
      };

      torrentingPort = lib.mkOption {
        type = lib.types.nullOr lib.types.port;
        default = null;
        description = "Optional fixed BitTorrent listening port (leave null when using dynamic NAT-PMP port forwarding).";
      };

      downloadDir = lib.mkOption {
        type = lib.types.str;
        default = "/mnt/data/torrents";
        description = "Default download directory inside the host/container.";
      };

      allowedLocalSubnets = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = ''
          Subnets whitelisted for passwordless qBittorrent WebUI access.
          Keep empty (default) when proxying via Caddy so the reverse proxy's source IP
          does not bypass authentication for external/LAN clients.
        '';
      };

      openFirewall = lib.mkOption {
        type = lib.types.bool;
        default = !protonVpnEnabled;
        defaultText = lib.literalExpression "!protonVpnEnabled";
        description = "Open qBittorrent ports in the standard NixOS firewall (disabled by default when Proton VPN killswitch is active).";
      };

      vpnInterface = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional network interface to bind BitTorrent traffic to (auto-detected from protonvpn when enabled).";
      };

      bindToUnit = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional systemd unit to order qBittorrent after and bind to (auto-detected from protonvpn when enabled).";
      };
    };

    config = lib.mkMerge [
      {
        users.groups.${cfg.mediaGroup} = lib.mkDefault {};

        services.qbittorrent = {
          enable = true;
          group = cfg.mediaGroup;
          webuiPort = cfg.webuiPort;
          torrentingPort = cfg.torrentingPort;
          openFirewall = cfg.openFirewall;
          extraArgs = ["--confirm-legal-notice"];
          serverConfig = {
            LegalNotice.Accepted = true;
            BitTorrent.Session =
              {
                DefaultSavePath = cfg.downloadDir;
              }
              // lib.optionalAttrs (effectiveVpnInterface != null) {
                Interface = effectiveVpnInterface;
                InterfaceName = effectiveVpnInterface;
              };
            Preferences.WebUI =
              {
                HostHeaderValidation = lib.mkDefault true;
                AuthSubnetWhitelistEnabled = cfg.allowedLocalSubnets != [];
                AuthSubnetWhitelist = lib.concatStringsSep ", " cfg.allowedLocalSubnets;
              }
              // lib.optionalAttrs qbtPortSyncEnabled {
                # Only bypass auth on 127.0.0.1 inside the container for local NAT-PMP port sync.
                LocalHostAuth = false;
              };
          };
        };

        networking.firewall.allowedUDPPorts =
          lib.optional (cfg.openFirewall && cfg.torrentingPort != null) cfg.torrentingPort;

        systemd.services.qbittorrent = {
          after = lib.optional (effectiveBindToUnit != null) effectiveBindToUnit;
          bindsTo = lib.optional (effectiveBindToUnit != null) effectiveBindToUnit;
          serviceConfig = {
            UMask = lib.mkForce "0002";
            ExecStartPost = lib.mkIf qbtPortSyncEnabled ["-${syncPortScript}"];
          };
        };
      }
      (lib.optionalAttrs hasProtonVpnModule {
        protonvpn = lib.mkIf protonVpnEnabled {
          allowedLocalTCPPorts = [cfg.webuiPort];
          staticForwardedPorts = lib.optional (cfg.torrentingPort != null) cfg.torrentingPort;
          portForwarding.qbittorrentSync = {
            enable = lib.mkDefault (cfg.torrentingPort == null);
            url = lib.mkDefault "http://127.0.0.1:${toString cfg.webuiPort}";
          };
        };
      })
    ];
  };
}
