{
  flake.modules.nixos.podman = {
    lib,
    config,
    ...
  }: let
    cfg = config.podman;
    hasForwardRules =
      cfg.externalInterface
      != null
      && (
        cfg.trustedForwardInterfaces
        != []
        || cfg.trustedForwardInterfaces6 != []
        || cfg.containerInterfaces != []
      );

    formatIfaces = ifaces: let
      uniqueIfaces = lib.unique ifaces;
    in
      if builtins.length uniqueIfaces == 1
      then "\"${builtins.head uniqueIfaces}\""
      else "{ ${lib.concatMapStringsSep ", " (i: "\"${i}\"") uniqueIfaces} }";

    extIface = "\"${cfg.externalInterface}\"";

    trustedRules4 =
      lib.optional (cfg.trustedForwardInterfaces != [])
      "iifname ${formatIfaces cfg.trustedForwardInterfaces} oifname ${extIface} meta nfproto ipv4 accept";

    trustedRules6 =
      lib.optional (cfg.trustedForwardInterfaces6 != [])
      "iifname ${formatIfaces cfg.trustedForwardInterfaces6} oifname ${extIface} meta nfproto ipv6 accept";

    containerIfaceExpr = formatIfaces cfg.containerInterfaces;

    containerBlockRules4 = lib.optionals (cfg.containerInterfaces != []) (
      map (
        subnet: "iifname ${containerIfaceExpr} oifname ${extIface} ip daddr ${subnet} drop"
      ) (lib.unique cfg.blockedLanSubnets)
    );

    containerBlockRules6 = lib.optionals (cfg.containerInterfaces != []) (
      map (
        subnet: "iifname ${containerIfaceExpr} oifname ${extIface} ip6 daddr ${subnet} drop"
      ) (lib.unique cfg.blockedLanSubnets6)
    );

    intraBridgePairs = lib.unique (
      lib.concatMap (
        iface:
          if lib.hasSuffix "*" iface
          then let
            prefix = lib.removeSuffix "*" iface;
          in
            map (n: ''"${prefix}${toString n}" . "${prefix}${toString n}"'') (lib.range 0 15)
          else [''"${iface}" . "${iface}"'']
      )
      cfg.containerInterfaces
    );

    containerIntraBridge =
      lib.optional (intraBridgePairs != [])
      "iifname . oifname { ${lib.concatStringsSep ", " intraBridgePairs} } accept";

    dnsBindPort = config.virtualisation.containers.containersConf.settings.network.dns_bind_port or 1153;

    containerAllowWan =
      lib.optional (cfg.containerInterfaces != [])
      "iifname ${containerIfaceExpr} oifname ${extIface} accept";

    renderedForwardRules =
      trustedRules4
      ++ trustedRules6
      ++ containerIntraBridge
      ++ containerBlockRules4
      ++ containerBlockRules6
      ++ containerAllowWan;
  in {
    key = "flake.modules.nixos.podman";

    options = {
      podman = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to enable Podman with Docker CLI and socket compatibility.";
        };

        addUserToGroup = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether to add admin users (users.users.<name>.isAdmin) to the podman group.";
        };

        externalInterface = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Host uplink interface used to scope forwarding and block container LAN egress in nftables.";
        };

        containerInterfaces = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Container bridge interface patterns allowed to egress to WAN via externalInterface after LAN-block rules (podman* is always included when enabled).";
        };

        blockedLanSubnets = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "IPv4 CIDRs blocked from new container egress out externalInterface.";
        };

        blockedLanSubnets6 = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "IPv6 CIDRs blocked from new container egress out externalInterface.";
        };

        trustedForwardInterfaces = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Non-container interfaces allowed to forward IPv4 traffic out externalInterface.";
        };

        trustedForwardInterfaces6 = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Non-container interfaces allowed to forward IPv6 traffic out externalInterface.";
        };
      };

      users.users = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule (userArgs: {
            config.extraGroups = lib.mkIf (cfg.enable && cfg.addUserToGroup && (userArgs.config.isAdmin or false)) ["podman"];
          })
        );
      };
    };

    config = lib.mkIf cfg.enable {
      podman.containerInterfaces = ["podman*"];

      assertions = [
        {
          assertion = hasForwardRules -> config.networking.nftables.enable;
          message = "podman forwarding rules require networking.nftables.enable = true.";
        }
      ];

      virtualisation.podman = {
        enable = true;
        dockerCompat = true;
        dockerSocket.enable = true;
        # Disabled because `podman system prune -f` deletes unused custom networks (e.g. pterodactyl_nw)
        # and stopped game containers; weekly image-only pruning is handled by podman-image-prune below.
        autoPrune.enable = lib.mkDefault false;
        defaultNetwork.settings.dns_enabled = lib.mkDefault true;
        # Upstream opens TCP/UDP 53 when true, which would expose host DNS (Pi-hole *:53) to containers;
        # Netavark DNATs container port-53 queries to dns_bind_port before INPUT, so only dns_bind_port is needed.
        dns.openFirewall = lib.mkDefault false;
      };

      # Avoid port 53 collisions with host DNS servers (e.g. Pi-hole FTL listening on *:53).
      # Netavark DNATs container port-53 queries to dns_bind_port before the input chain.
      virtualisation.containers = {
        containersConf.settings.network.dns_bind_port = lib.mkDefault 1153;
        registries.settings.unqualified-search-registries = lib.mkDefault ["docker.io"];
      };

      systemd.services.podman-image-prune = {
        description = "Prune unused Podman images";
        restartIfChanged = false;
        unitConfig.X-StopOnRemoval = false;
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${lib.getExe config.virtualisation.podman.package} image prune -f";
        };
      };

      systemd.timers.podman-image-prune = {
        description = "Weekly Podman image prune timer";
        wantedBy = ["timers.target"];
        timerConfig = {
          OnCalendar = "weekly";
          Persistent = true;
          RandomizedDelaySec = "1h";
        };
      };

      networking.firewall = lib.mkMerge [
        (lib.mkIf (config.networking.firewall.backend != "firewalld" && config.virtualisation.podman.dns.interfaces != []) {
          interfaces = lib.genAttrs config.virtualisation.podman.dns.interfaces (_: {
            allowedUDPPorts = [dnsBindPort];
            allowedTCPPorts = [dnsBindPort];
          });
        })
        (lib.mkIf hasForwardRules {
          filterForward = true;
          extraForwardRules = lib.concatStringsSep "\n" renderedForwardRules;
        })
      ];
    };
  };
}
