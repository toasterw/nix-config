{
  flake.modules.nixos.protonvpn = {
    lib,
    config,
    ...
  }: let
    cfg = config.protonvpn;
    pf = cfg.portForwarding;

    isIPv6 = lib.hasInfix ":";
    endpointIsIPv6 = isIPv6 cfg.endpointIP;
    endpointFamily =
      if endpointIsIPv6
      then "ip6"
      else "ip";
    endpointAddr =
      if endpointIsIPv6
      then "[${cfg.endpointIP}]"
      else cfg.endpointIP;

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
        ''oifname "${cfg.interfaceName}" accept''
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
            dns = cfg.dns;
            privateKeyFile = cfg.privateKeyFile;
            peers = [
              {
                publicKey = cfg.peerPublicKey;
                endpoint = "${endpointAddr}:${toString cfg.endpointPort}";
                allowedIPs = [
                  "0.0.0.0/0"
                  "::/0"
                ];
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
      systemd.services."wg-quick-${cfg.interfaceName}" = {
        after = ["systemd-resolved.service" "nftables.service"];
        requires = ["nftables.service"];
        bindsTo = ["nftables.service"];
      };
    };
  };
}
