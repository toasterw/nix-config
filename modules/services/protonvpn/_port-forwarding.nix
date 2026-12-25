{
  lib,
  pkgs,
  config,
  ...
}: let
  cfg = config.protonvpn;
  pf = cfg.portForwarding;
  wgUnit = "wg-quick-${cfg.interfaceName}.service";
  qbtUrl = lib.removeSuffix "/" pf.qbittorrentSync.url;
  reloadPortForward = pkgs.writeShellScript "protonvpn-reload-port-forward" ''
    if ${pkgs.systemd}/bin/systemctl is-active --quiet ${lib.escapeShellArg wgUnit}; then
      exec ${pkgs.systemd}/bin/systemctl start --no-block protonvpn-port-forward.service
    fi
  '';
in {
  # NOTE: This job must never be enqueued during boot. A hanging oneshot in the boot job queue
  # prevents systemd from sending READY=1, so systemd-nspawn containers (Type=notify) hit
  # TimeoutStartSec and get killed/restarted in a loop. The timer below (OnActiveSec=5s after
  # the tunnel is up) is the only startup trigger, and natpmpc is bounded by `timeout`.
  options.protonvpn.portForwarding = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable automated Proton VPN NAT-PMP port forwarding renewal.";
    };

    gateway = lib.mkOption {
      type = lib.types.str;
      default = "10.2.0.1";
      description = "Proton VPN NAT-PMP gateway IP inside the WireGuard tunnel.";
    };

    interval = lib.mkOption {
      type = lib.types.str;
      default = "45s";
      description = "Systemd timer interval for renewing the NAT-PMP lease.";
    };

    leaseDuration = lib.mkOption {
      type = lib.types.ints.positive;
      default = 60;
      description = "NAT-PMP port mapping lifetime in seconds.";
    };

    portFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/protonvpn/forwarded-port";
      description = "Runtime file storing the active forwarded port.";
    };

    qbittorrentSync = {
      enable = lib.mkEnableOption "syncing the NAT-PMP forwarded port to qBittorrent's WebUI API";

      url = lib.mkOption {
        type = lib.types.str;
        default = "http://127.0.0.1:8080";
        description = "Base URL of the local qBittorrent WebUI API.";
      };
    };
  };

  config = lib.mkIf (cfg.enable && pf.enable) {
    systemd.services.protonvpn-port-forward = {
      description = "Renew Proton VPN NAT-PMP port forwarding";
      after = [
        wgUnit
        "nftables.service"
      ];
      requires = [
        wgUnit
        "nftables.service"
      ];
      partOf = [wgUnit];

      path =
        [
          pkgs.coreutils
          pkgs.gawk
          pkgs.libnatpmp
          pkgs.nftables
        ]
        ++ lib.optionals pf.qbittorrentSync.enable [
          pkgs.curl
          pkgs.jq
        ];

      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "30s";
        RuntimeDirectory = "protonvpn";
        RuntimeDirectoryPreserve = true;
        CapabilityBoundingSet = ["CAP_NET_ADMIN"];
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
      };

      script = ''
        set -euo pipefail

        gateway=${lib.escapeShellArg pf.gateway}
        lifetime=${toString pf.leaseDuration}
        port_file=${lib.escapeShellArg pf.portFile}

        # natpmpc retries with exponential backoff for ~2 minutes when the gateway is silent.
        if ! udp_out=$(timeout 10 natpmpc -a 1 0 udp "$lifetime" -g "$gateway"); then
          echo "protonvpn-port-forward: no NAT-PMP reply from $gateway (UDP); is the tunnel up and was the Proton config generated with NAT-PMP on a P2P server?" >&2
          exit 1
        fi
        if ! tcp_out=$(timeout 10 natpmpc -a 1 0 tcp "$lifetime" -g "$gateway"); then
          echo "protonvpn-port-forward: no NAT-PMP reply from $gateway (TCP)" >&2
          exit 1
        fi

        udp_port=$(printf '%s\n' "$udp_out" | awk '/^Mapped public port [0-9]+ protocol / { print $4; exit }')
        tcp_port=$(printf '%s\n' "$tcp_out" | awk '/^Mapped public port [0-9]+ protocol / { print $4; exit }')

        for p in "$udp_port" "$tcp_port"; do
          if ! [[ "$p" =~ ^[0-9]+$ ]] || (( p < 1 || p > 65535 )); then
            echo "protonvpn-port-forward: failed to parse forwarded port (udp='$udp_port', tcp='$tcp_port')" >&2
            exit 1
          fi
        done

        if [[ "$udp_port" != "$tcp_port" ]]; then
          echo "protonvpn-port-forward: warning: UDP ($udp_port) != TCP ($tcp_port); using TCP port" >&2
          nft_ports="$tcp_port, $udp_port"
        else
          nft_ports="$tcp_port"
        fi
        port="$tcp_port"

        mkdir -p "$(dirname "$port_file")"
        prev_port=""
        if [[ -f "$port_file" ]]; then
          prev_port=$(cat "$port_file" || true)
        fi

        nft -f - <<EOF
        flush set inet vpn-killswitch forwarded_ports
        add element inet vpn-killswitch forwarded_ports { $nft_ports }
        EOF

        if [[ "$port" != "$prev_port" ]]; then
          printf '%s\n' "$port" > "$port_file"
          echo "protonvpn-port-forward: forwarded port updated to $port (was: ''${prev_port:-none})"
        fi

        ${lib.optionalString pf.qbittorrentSync.enable ''
          qbt_url=${lib.escapeShellArg qbtUrl}
          if current_port=$(curl -fsS --max-time 5 "$qbt_url/api/v2/app/preferences" | jq -r '.listen_port // empty'); then
            if [[ "$current_port" != "$port" ]]; then
              if curl -fsS --max-time 5 -X POST "$qbt_url/api/v2/app/setPreferences" \
                -H "Referer: $qbt_url/" \
                --data-urlencode "json={\"listen_port\":$port}"; then
                echo "protonvpn-port-forward: synced qBittorrent listen_port to $port (was: ''${current_port:-unknown})"
              else
                echo "protonvpn-port-forward: warning: failed to update qBittorrent listen_port at $qbt_url" >&2
              fi
            fi
          else
            echo "protonvpn-port-forward: warning: qBittorrent WebUI unreachable at $qbt_url; will retry on next renewal" >&2
          fi
        ''}
      '';
    };

    systemd.timers.protonvpn-port-forward = {
      description = "Periodic Proton VPN NAT-PMP port forwarding renewal";
      after = [wgUnit];
      bindsTo = [wgUnit];
      wantedBy = [wgUnit];
      timerConfig = {
        OnActiveSec = "5s";
        OnUnitInactiveSec = pf.interval;
        AccuracySec = "1s";
        Unit = "protonvpn-port-forward.service";
      };
    };

    # Repopulate the dynamic forwarded_ports set when vpn-killswitch is reloaded at runtime.
    # (No ExecStartPost: nftables starts during boot, and the timer repopulates within 5-45s.)
    systemd.services.nftables.serviceConfig.ExecReload = lib.mkAfter ["-${reloadPortForward}"];
  };
}
