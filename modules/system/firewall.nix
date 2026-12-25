{
  flake.modules.nixos.firewall = {
    lib,
    config,
    ...
  }: let
    cfg = config.firewall;

    ruleSubmodule = lib.types.submodule {
      options = {
        interfaces = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Optional input interface names used to scope this rule with nftables iifname.";
        };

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

    formatIifPrefix = interfaces: let
      uniqueIfaces = lib.unique interfaces;
    in
      if uniqueIfaces == []
      then ""
      else if builtins.length uniqueIfaces == 1
      then "iifname \"${builtins.head uniqueIfaces}\" "
      else "iifname { ${lib.concatMapStringsSep ", " (i: "\"${i}\"") uniqueIfaces} } ";

    formatPorts = ports: let
      uniquePorts = lib.unique ports;
    in
      if builtins.length uniquePorts == 1
      then toString (builtins.head uniquePorts)
      else "{ ${lib.concatMapStringsSep ", " toString uniquePorts} }";

    mkRulesForSubnet = interfaces: proto: ports: subnets: let
      iifPrefix = formatIifPrefix interfaces;
    in
      lib.optionals (ports != []) (
        map (
          subnet: let
            family =
              if lib.hasInfix ":" subnet
              then "ip6"
              else "ip";
          in "${iifPrefix}${family} saddr ${subnet} ${proto} dport ${formatPorts ports} accept"
        ) (lib.unique subnets)
      );

    activeRules = builtins.filter (r: r.subnets != [] && (r.tcpPorts != [] || r.udpPorts != [])) cfg.subnetRules;

    renderedRules = lib.unique (
      lib.concatMap (
        r:
          mkRulesForSubnet r.interfaces "tcp" r.tcpPorts r.subnets
          ++ mkRulesForSubnet r.interfaces "udp" r.udpPorts r.subnets
      )
      activeRules
    );
  in {
    key = "flake.modules.nixos.firewall";

    options.firewall = {
      subnetRules = lib.mkOption {
        type = lib.types.listOf ruleSubmodule;
        default = [];
        description = "Per-subnet nftables input accept rules. Emits one rule per subnet to avoid anonymous set interval-overlap errors.";
      };

      isolation = {
        defaultAllow = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "127.0.0.0/8"
            "::1/128"
          ];
          description = "Base IPAddressAllow prefixes applied to every service in firewall.isolatedServices.";
        };

        extraAllow = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Additional host-wide IPAddressAllow prefixes merged with isolation.defaultAllow.";
        };

        deny = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "10.0.0.0/8"
            "172.16.0.0/12"
            "192.168.0.0/16"
            "169.254.0.0/16"
            "fc00::/7"
            "fe80::/10"
          ];
          description = "IPAddressDeny prefixes applied to every service in firewall.isolatedServices.";
        };

        extraDeny = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Additional host-wide IPAddressDeny prefixes merged with isolation.deny.";
        };
      };

      isolatedServices = lib.mkOption {
        type = lib.types.attrsOf (lib.types.listOf lib.types.str);
        default = {};
        example = {
          sonarr = ["10.200.0.2/32"];
          jellyfin = [];
        };
        description = "Map of systemd service name -> extra IPAddressAllow prefixes for cgroup BPF LAN isolation.";
      };
    };

    config = {
      networking.nftables.enable = lib.mkDefault true;

      assertions = [
        {
          assertion = activeRules != [] -> config.networking.nftables.enable;
          message = "firewall.subnetRules requires networking.nftables.enable = true.";
        }
      ];

      networking.firewall.extraInputRules = lib.mkIf (renderedRules != []) (
        lib.concatStringsSep "\n" renderedRules
      );

      systemd.services =
        lib.mapAttrs (_: extraAllow: {
          serviceConfig = {
            IPAddressDeny = lib.unique (cfg.isolation.deny ++ cfg.isolation.extraDeny);
            IPAddressAllow = lib.unique (cfg.isolation.defaultAllow ++ cfg.isolation.extraAllow ++ extraAllow);
          };
        })
        cfg.isolatedServices;
    };
  };
}
