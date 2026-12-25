{
  flake.modules.nixos.qbittorrent = {
    lib,
    pkgs,
    config,
    options,
    ...
  }: let
    cfg = config.qbittorrent;
    qbtCfg = config.services.qbittorrent;
    webuiPort =
      if qbtCfg.webuiPort != null
      then qbtCfg.webuiPort
      else 8080;
    hasProtonVpnModule = options ? protonvpn;
    protonVpnEnabled = hasProtonVpnModule && config.protonvpn.enable;
    qbtPortSyncEnabled =
      protonVpnEnabled
      && config.protonvpn.portForwarding.enable
      && config.protonvpn.portForwarding.qbittorrentSync.enable;

    syncPortScript = pkgs.writeShellScript "qbittorrent-sync-port" ''
      wg_unit=${lib.escapeShellArg "wg-quick-${config.protonvpn.interfaceName}.service"}
      if ! ${pkgs.systemd}/bin/systemctl is-active --quiet "$wg_unit"; then
        exit 0
      fi
      qbt_url=${lib.escapeShellArg "http://127.0.0.1:${toString webuiPort}"}
      for _ in $(${pkgs.coreutils}/bin/seq 1 15); do
        if ${pkgs.curl}/bin/curl -fsS --max-time 1 "$qbt_url/api/v2/app/version" >/dev/null 2>&1; then
          break
        fi
        ${pkgs.coreutils}/bin/sleep 1
      done
      exec ${pkgs.systemd}/bin/systemctl start --no-block protonvpn-port-forward.service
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
          Only whitelist a reverse-proxy/host veth IP when SSO and host-side skuid firewalling gate access.
        '';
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
        users.groups.${qbtCfg.group} = lib.mkDefault {};

        services.qbittorrent = {
          enable = true;
          group = lib.mkDefault "media";
          webuiPort = lib.mkDefault 8080;
          openFirewall = lib.mkDefault (!protonVpnEnabled);
          extraArgs = lib.mkDefault ["--confirm-legal-notice"];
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
          lib.optional (qbtCfg.openFirewall && qbtCfg.torrentingPort != null) qbtCfg.torrentingPort;

        systemd.services.qbittorrent = {
          after = lib.optional (effectiveBindToUnit != null) effectiveBindToUnit;
          bindsTo = lib.optional (effectiveBindToUnit != null) effectiveBindToUnit;
          serviceConfig = {
            UMask = lib.mkForce "0002";
            # Run privileged (+) so systemctl has AF_UNIX and permissions to trigger port sync.
            ExecStartPost = lib.mkIf qbtPortSyncEnabled ["-+${syncPortScript}"];
          };
        };
      }
      (lib.optionalAttrs hasProtonVpnModule {
        protonvpn = lib.mkIf protonVpnEnabled {
          allowedLocalTCPPorts = [webuiPort];
          staticForwardedPorts = lib.optional (qbtCfg.torrentingPort != null) qbtCfg.torrentingPort;
          portForwarding.qbittorrentSync = {
            enable = lib.mkDefault (qbtCfg.torrentingPort == null);
            url = lib.mkDefault "http://127.0.0.1:${toString webuiPort}";
          };
        };
      })
    ];
  };
}
