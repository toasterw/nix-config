{
  flake.modules.nixos.protonvpn = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.protonvpn;
    pf = cfg.portForwarding;

    isIPv6 = lib.hasInfix ":";
    endpointIsIPv6 = isIPv6 cfg.endpointIP;
    tunnelHasIPv6 = lib.any isIPv6 cfg.address;
    endpointFamily =
      if endpointIsIPv6
      then "ip6"
      else "ip";
    endpointProto =
      if endpointIsIPv6
      then "-6"
      else "-4";
    endpointPrefixLen =
      if endpointIsIPv6
      then "128"
      else "32";
    endpointAddr =
      if endpointIsIPv6
      then "[${cfg.endpointIP}]"
      else cfg.endpointIP;
    routeTable = 51820;

    postUpScript = ''
      set -euo pipefail
      iface=${lib.escapeShellArg cfg.interfaceName}
      table=${toString routeTable}

      pub=$(${pkgs.wireguard-tools}/bin/wg show "$iface" public-key || true)
      if [[ -z "$pub" || "$pub" == "(none)" ]]; then
        echo "protonvpn: failed to load WireGuard private key from ${cfg.privateKeyFile}" >&2
        exit 1
      fi

      ${pkgs.wireguard-tools}/bin/wg set "$iface" fwmark "$table"

      # Pin an explicit host route to the WireGuard endpoint via the current uplink so
      # return packets from the endpoint pass reverse-path filtering without needing
      # net.ipv4.conf.all.src_valid_mark=1 (which fails on read-only /proc/sys in containers).
      route_line=$(${pkgs.iproute2}/bin/ip ${endpointProto} route get ${lib.escapeShellArg cfg.endpointIP} 2>/dev/null | ${pkgs.coreutils}/bin/head -n1 || true)
      gw=$(printf '%s\n' "$route_line" | ${pkgs.gawk}/bin/awk '{ for (i=1; i<=NF; i++) if ($i == "via") { print $(i+1); exit } }')
      dev=$(printf '%s\n' "$route_line" | ${pkgs.gawk}/bin/awk '{ for (i=1; i<=NF; i++) if ($i == "dev") { print $(i+1); exit } }')
      if [[ -n "$dev" && "$dev" != "$iface" ]]; then
        if [[ -n "$gw" ]]; then
          ${pkgs.iproute2}/bin/ip ${endpointProto} route replace ${lib.escapeShellArg "${cfg.endpointIP}/${endpointPrefixLen}"} via "$gw" dev "$dev"
        else
          ${pkgs.iproute2}/bin/ip ${endpointProto} route replace ${lib.escapeShellArg "${cfg.endpointIP}/${endpointPrefixLen}"} dev "$dev"
        fi
      fi

      while ${pkgs.iproute2}/bin/ip -4 rule del table "$table" 2>/dev/null; do :; done
      while ${pkgs.iproute2}/bin/ip -4 rule del table main suppress_prefixlength 0 2>/dev/null; do :; done
      ${pkgs.iproute2}/bin/ip -4 route replace 0.0.0.0/0 dev "$iface" table "$table"
      ${pkgs.iproute2}/bin/ip -4 rule add not fwmark "$table" table "$table" priority 32765
      ${pkgs.iproute2}/bin/ip -4 rule add table main suppress_prefixlength 0 priority 32764

      ${lib.optionalString tunnelHasIPv6 ''
        if [[ -r /proc/sys/net/ipv6/conf/all/disable_ipv6 ]] && [[ "$(< /proc/sys/net/ipv6/conf/all/disable_ipv6)" == "0" ]]; then
          while ${pkgs.iproute2}/bin/ip -6 rule del table "$table" 2>/dev/null; do :; done
          while ${pkgs.iproute2}/bin/ip -6 rule del table main suppress_prefixlength 0 2>/dev/null; do :; done
          ${pkgs.iproute2}/bin/ip -6 route replace ::/0 dev "$iface" table "$table"
          ${pkgs.iproute2}/bin/ip -6 rule add not fwmark "$table" table "$table" priority 32765
          ${pkgs.iproute2}/bin/ip -6 rule add table main suppress_prefixlength 0 priority 32764
        fi
      ''}
      ${lib.optionalString (config.services.resolved.enable && cfg.dns != []) ''
        ${pkgs.systemd}/bin/resolvectl dns "$iface" ${lib.escapeShellArgs cfg.dns}
        ${pkgs.systemd}/bin/resolvectl domain "$iface" "~."
      ''}
    '';

    postDownScript = ''
      iface=${lib.escapeShellArg cfg.interfaceName}
      table=${toString routeTable}
      ${lib.optionalString (config.services.resolved.enable && cfg.dns != []) ''
        ${pkgs.systemd}/bin/resolvectl revert "$iface" 2>/dev/null || true
      ''}
      while ${pkgs.iproute2}/bin/ip -4 rule del table "$table" 2>/dev/null; do :; done
      while ${pkgs.iproute2}/bin/ip -4 rule del table main suppress_prefixlength 0 2>/dev/null; do :; done
      ${pkgs.iproute2}/bin/ip -4 route flush table "$table" 2>/dev/null || true
      ${lib.optionalString tunnelHasIPv6 ''
        while ${pkgs.iproute2}/bin/ip -6 rule del table "$table" 2>/dev/null; do :; done
        while ${pkgs.iproute2}/bin/ip -6 rule del table main suppress_prefixlength 0 2>/dev/null; do :; done
        ${pkgs.iproute2}/bin/ip -6 route flush table "$table" 2>/dev/null || true
      ''}
      ${pkgs.iproute2}/bin/ip ${endpointProto} route del ${lib.escapeShellArg "${cfg.endpointIP}/${endpointPrefixLen}"} 2>/dev/null || true
    '';

    uniqueLocalSubnets = lib.unique cfg.allowedLocalSubnets;
    hasIPv6 = lib.any isIPv6 uniqueLocalSubnets || endpointIsIPv6;

    localTcpPortSet = lib.concatMapStringsSep ", " toString (lib.unique cfg.allowedLocalTCPPorts);
    staticPortSet = lib.concatMapStringsSep ", " toString (lib.unique cfg.staticForwardedPorts);
    hasLocalPorts = cfg.allowedLocalTCPPorts != [];

    inputRules =
      [
        ''iifname "lo" accept''
        "ct state invalid drop"
        "ct state established,related accept"
      ]
      ++ lib.optionals hasLocalPorts (
        map (
          subnet: let
            family =
              if isIPv6 subnet
              then "ip6"
              else "ip";
          in ''iifname != "${cfg.interfaceName}" ${family} saddr ${subnet} tcp dport { ${localTcpPortSet} } accept''
        )
        uniqueLocalSubnets
      )
      ++ lib.optional hasIPv6 "icmpv6 type { nd-neighbor-solicit, nd-neighbor-advert, nd-router-advert } accept"
      ++ lib.optionals (cfg.staticForwardedPorts != []) [
        ''iifname "${cfg.interfaceName}" tcp dport { ${staticPortSet} } accept''
        ''iifname "${cfg.interfaceName}" udp dport { ${staticPortSet} } accept''
      ]
      ++ lib.optionals pf.enable [
        ''iifname "${cfg.interfaceName}" tcp dport @forwarded_ports accept''
        ''iifname "${cfg.interfaceName}" udp dport @forwarded_ports accept''
      ];

    outputRules =
      [
        ''oifname "lo" accept''
        "ct state invalid drop"
        "ct state established,related accept"
        (
          if tunnelHasIPv6
          then ''oifname "${cfg.interfaceName}" accept''
          else ''oifname "${cfg.interfaceName}" meta nfproto ipv4 accept''
        )
      ]
      ++ lib.optional hasIPv6 "icmpv6 type { nd-neighbor-solicit, nd-neighbor-advert, nd-router-solicit } accept"
      ++ lib.optional (cfg.endpointIP != "")
      "${endpointFamily} daddr ${cfg.endpointIP} udp dport ${toString cfg.endpointPort} accept";

    indent = lines: lib.concatMapStringsSep "\n" (l: "  ${l}") lines;
  in {
    key = "flake.modules.nixos.protonvpn";

    imports = [./_port-forwarding.nix];

    options.protonvpn = {
      enable = lib.mkEnableOption "Proton VPN WireGuard tunnel with strict nftables killswitch";

      interfaceName = lib.mkOption {
        type = lib.types.str;
        default = "wg0";
        description = "WireGuard interface name.";
      };

      address = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = ["10.2.0.2/32"];
        description = "Tunnel interface IP addresses assigned by Proton VPN.";
      };

      dns = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = ["10.2.0.1"];
        description = "DNS servers used while the Proton VPN tunnel is active.";
      };

      privateKeyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/run/secrets/wg-private-key";
        description = "Path to the WireGuard private key file (e.g. sops-nix secret path).";
      };

      peerPublicKey = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Proton VPN WireGuard peer public key.";
      };

      endpointIP = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Proton VPN WireGuard endpoint IP address.";
      };

      endpointPort = lib.mkOption {
        type = lib.types.port;
        default = 51820;
        description = "Proton VPN WireGuard endpoint UDP port.";
      };

      allowedLocalSubnets = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = ["10.200.0.1/32"];
        description = "Directly routed local IPs/subnets allowed to reach allowedLocalTCPPorts past the killswitch.";
      };

      allowedLocalTCPPorts = lib.mkOption {
        type = lib.types.listOf lib.types.port;
        default = [];
        description = "Local TCP ports reachable from allowedLocalSubnets past the killswitch (e.g. WebUIs).";
      };

      staticForwardedPorts = lib.mkOption {
        type = lib.types.listOf lib.types.port;
        default = [];
        description = "Optional static TCP/UDP ports allowed inbound on the VPN interface.";
      };
    };

    config = lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = cfg.privateKeyFile != null && cfg.peerPublicKey != "" && cfg.endpointIP != "";
          message = "protonvpn requires privateKeyFile, peerPublicKey, and endpointIP when enabled.";
        }
        {
          assertion = cfg.address != [];
          message = "protonvpn.address must not be empty when enabled.";
        }
      ];

      networking = {
        nameservers = lib.mkForce [];
        wg-quick.interfaces = lib.mkIf (cfg.privateKeyFile != null) {
          ${cfg.interfaceName} = {
            address = cfg.address;
            # Configure DNS via resolvectl in postUp when systemd-resolved is active
            # to avoid openresolv/resolvconf signature mismatches on stub-resolv.conf.
            dns = lib.mkIf (!config.services.resolved.enable) cfg.dns;
            privateKeyFile = cfg.privateKeyFile;
            # Manage policy routing in postUp/postDown instead of wg-quick's add_default,
            # which runs `sysctl net.ipv4.conf.all.src_valid_mark=1` and fails on read-only
            # /proc/sys inside systemd-nspawn containers.
            table = "off";
            postUp = postUpScript;
            postDown = postDownScript;
            peers = [
              {
                publicKey = cfg.peerPublicKey;
                endpoint = "${endpointAddr}:${toString cfg.endpointPort}";
                allowedIPs = ["0.0.0.0/0"] ++ lib.optional tunnelHasIPv6 "::/0";
                persistentKeepalive = 25;
              }
            ];
          };
        };

        firewall.enable = lib.mkForce false;
        nftables = {
          enable = true;
          tables.vpn-killswitch = {
            family = "inet";
            content = ''
              ${lib.optionalString pf.enable ''
                set forwarded_ports {
                  type inet_service
                }

              ''}chain input {
                type filter hook input priority filter; policy drop;
              ${indent inputRules}
              }

              chain output {
                type filter hook output priority filter; policy drop;
              ${indent outputRules}
              }

              chain forward {
                type filter hook forward priority filter; policy drop;
              }
            '';
          };
        };
      };
      services.resolved.settings.Resolve.FallbackDNS =
        lib.mkIf config.services.resolved.enable (lib.mkDefault []);

      systemd.services."wg-quick-${cfg.interfaceName}" = {
        after = ["systemd-resolved.service" "nftables.service"];
        wants = lib.optional config.services.resolved.enable "systemd-resolved.service";
        requires = ["nftables.service"];
        bindsTo = ["nftables.service"];
      };
    };
  };
}
