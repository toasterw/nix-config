{
  flake.modules.nixos.wireguard-server = {
    lib,
    config,
    ...
  }: let
    cfg = config.wireguard-server;

    peerSubmodule = lib.types.submodule {
      options = {
        name = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "phone";
          description = "Optional human-readable peer name (used for documentation and unit/credential naming).";
        };

        publicKey = lib.mkOption {
          type = lib.types.str;
          example = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=";
          description = "Base64 WireGuard public key of the client peer.";
        };

        presharedKeyFile = lib.mkOption {
          type = lib.types.nullOr lib.types.externalPath;
          default = null;
          example = "/run/secrets/wireguard-server/psk-phone";
          description = "Optional path to a preshared key file (sops-nix compatible) for post-quantum resistance.";
        };

        allowedIPs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          example = ["10.100.0.2/32"];
          description = "VPN IP/CIDR addresses assigned to this peer.";
        };
      };
    };

    mkPeer = peer:
      {
        inherit (peer) publicKey allowedIPs;
      }
      // lib.optionalAttrs (peer.name != null) {
        inherit (peer) name;
      }
      // lib.optionalAttrs (peer.presharedKeyFile != null) {
        presharedKeyFile = toString peer.presharedKeyFile;
      };
  in {
    key = "flake.modules.nixos.wireguard-server";

    options.wireguard-server = {
      enable = lib.mkEnableOption "self-hosted WireGuard VPN server for LAN access and full-tunnel internet egress";

      interfaceName = lib.mkOption {
        type = lib.types.str;
        default = "wg-vpn";
        description = "WireGuard server network interface name.";
      };

      address = lib.mkOption {
        type = lib.types.str;
        default = "10.100.0.1/24";
        description = "IPv4 address and prefix length for the WireGuard server interface.";
      };

      address6 = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "fd00:100::1/64";
        description = "Optional IPv6 address and prefix length for the WireGuard server interface.";
      };

      listenPort = lib.mkOption {
        type = lib.types.port;
        default = 51820;
        description = "UDP port the WireGuard server listens on.";
      };

      externalInterface = lib.mkOption {
        type = lib.types.str;
        default = "enp3s0";
        description = "Host uplink interface used for NAT masquerading to LAN and WAN.";
      };

      privateKeyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.externalPath;
        default = null;
        example = "/run/secrets/wireguard-server/private-key";
        description = "Path to the server's WireGuard private key file (sops-nix compatible).";
      };

      openFirewall = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Open UDP listenPort in the host firewall.";
      };

      trustInterface = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Add the WireGuard interface to networking.firewall.trustedInterfaces so peers can reach all host services.";
      };

      peers = lib.mkOption {
        type = lib.types.listOf peerSubmodule;
        default = [];
        description = "Client peers allowed to connect to this WireGuard server.";
      };
    };

    config = lib.mkIf cfg.enable (let
      active = cfg.peers != [];
    in {
      assertions = [
        {
          assertion = cfg.privateKeyFile != null;
          message = "wireguard-server.privateKeyFile must be set when wireguard-server is enabled.";
        }
        {
          assertion =
            config.networking.nat.externalInterface
            == null
            || config.networking.nat.externalInterface == cfg.externalInterface;
          message = "wireguard-server.externalInterface (${cfg.externalInterface}) conflicts with networking.nat.externalInterface (${toString config.networking.nat.externalInterface}).";
        }
      ];

      # Only bring up the WireGuard netdev, NAT (including IPv6), and firewall rules once peers exist,
      # avoiding an inert wg-vpn interface and unintended global networking.nat.enableIPv6 side-effects.
      networking = lib.mkIf active {
        wireguard.interfaces = lib.mkIf (cfg.privateKeyFile != null) {
          ${cfg.interfaceName} = {
            ips = [cfg.address] ++ lib.optional (cfg.address6 != null) cfg.address6;
            listenPort = cfg.listenPort;
            privateKeyFile = toString cfg.privateKeyFile;
            peers = map mkPeer cfg.peers;
          };
        };

        nat = {
          enable = true;
          enableIPv6 = lib.mkIf (cfg.address6 != null) true;
          internalInterfaces = [cfg.interfaceName];
          externalInterface = lib.mkDefault cfg.externalInterface;
        };

        firewall = {
          allowedUDPPorts = lib.mkIf cfg.openFirewall [cfg.listenPort];
          trustedInterfaces = lib.mkIf cfg.trustInterface [cfg.interfaceName];
        };
      };

      systemd.network.wait-online.ignoredInterfaces = lib.mkIf active [cfg.interfaceName];
    });
  };
}
