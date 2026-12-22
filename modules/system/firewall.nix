{
  flake.modules.nixos.firewall = {
    lib,
    config,
    ...
  }: let
    cfg = config.firewall;

    ruleSubmodule = lib.types.submodule {
      options = {
        subnets = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "IPv4/IPv6 addresses or CIDRs allowed to reach the specified ports.";
        };

        tcpPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [];
          description = "TCP ports allowed for each subnet in this rule.";
        };

        udpPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [];
          description = "UDP ports allowed for each subnet in this rule.";
        };
      };
    };

    formatPorts = ports: let
      uniquePorts = lib.unique ports;
    in
      if builtins.length uniquePorts == 1
      then toString (builtins.head uniquePorts)
      else "{ ${lib.concatMapStringsSep ", " toString uniquePorts} }";

    mkRulesForSubnet = proto: ports: subnets:
      lib.optionals (ports != []) (
        map (
          subnet: let
            family =
              if lib.hasInfix ":" subnet
              then "ip6"
              else "ip";
          in "${family} saddr ${subnet} ${proto} dport ${formatPorts ports} accept"
        ) (lib.unique subnets)
      );

    activeRules = builtins.filter (r: r.subnets != [] && (r.tcpPorts != [] || r.udpPorts != [])) cfg.subnetRules;

    renderedRules = lib.unique (
      lib.concatMap (
        r:
          mkRulesForSubnet "tcp" r.tcpPorts r.subnets
          ++ mkRulesForSubnet "udp" r.udpPorts r.subnets
      )
      activeRules
    );
  in {
    key = "flake.modules.nixos.firewall";

    options.firewall.subnetRules = lib.mkOption {
      type = lib.types.listOf ruleSubmodule;
      default = [];
      description = "Per-subnet nftables input accept rules. Emits one rule per subnet to avoid anonymous set interval-overlap errors.";
    };

    config = {
      assertions = [
        {
          assertion = activeRules != [] -> config.networking.nftables.enable;
          message = "firewall.subnetRules requires networking.nftables.enable = true.";
        }
      ];

      networking.firewall.extraInputRules = lib.mkIf (renderedRules != []) (
        lib.concatStringsSep "\n" renderedRules
      );
    };
  };
}
