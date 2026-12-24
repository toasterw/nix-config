{
  flake.modules.nixos.docker = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.docker;
    hasIpv4Rules =
      cfg.trustedForwardInterfaces != []
      || (cfg.externalInterface != null && cfg.blockedLanSubnets != []);
    hasIpv6Rules =
      cfg.trustedForwardInterfaces6 != []
      || (cfg.externalInterface != null && cfg.blockedLanSubnets6 != []);
    hasDockerUserRules = hasIpv4Rules || hasIpv6Rules;

    reloadDockerForward = pkgs.writeShellScript "docker-forward-allow-reload" ''
      if ${pkgs.systemd}/bin/systemctl is-active --quiet docker.service; then
        exec ${pkgs.systemd}/bin/systemctl start --no-block docker-forward-allow.service
      fi
    '';

    mkDockerUserRules = tool: ifaces: blockedSubnets: let
      extQ = lib.optionalString (cfg.externalInterface != null) (lib.escapeShellArg cfg.externalInterface);
      outFlag = lib.optionalString (cfg.externalInterface != null) " -o ${extQ}";
      forwardRules = lib.concatMapStringsSep "\n" (iface: let
        q = lib.escapeShellArg iface;
      in ''
        ${tool} -A DOCKER-USER -i ${q}${outFlag} -j ACCEPT
        ${tool} -A DOCKER-USER -o ${q} -m conntrack --ctstate RELATED,ESTABLISHED,DNAT -j ACCEPT
      '') (lib.unique ifaces);
      blockRules =
        lib.optionalString (cfg.externalInterface != null && blockedSubnets != []) (
          lib.concatMapStringsSep "\n" (subnet: let
            sQ = lib.escapeShellArg subnet;
          in ''
            ${tool} -A DOCKER-USER ! -i ${extQ} -o ${extQ} -d ${sQ} -j DROP
          '') (lib.unique blockedSubnets)
        );
    in ''
      ${tool} -F DOCKER-USER
      ${tool} -A DOCKER-USER -m conntrack --ctstate RELATED,ESTABLISHED -j RETURN
      ${forwardRules}
      ${blockRules}
      ${tool} -A DOCKER-USER -j RETURN
    '';
  in {
    key = "flake.modules.nixos.docker";

    options = {
      docker = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to enable Docker.";
        };

        addUserToGroup = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to add admin users (users.users.<name>.isAdmin) to the docker group.";
        };

        externalInterface = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Host uplink interface used to scope trustedForwardInterfaces and block container LAN egress in DOCKER-USER.";
        };

        blockedLanSubnets = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "IPv4 CIDRs blocked from new Docker container egress out externalInterface.";
        };

        blockedLanSubnets6 = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "IPv6 CIDRs blocked from new Docker container egress out externalInterface.";
        };

        trustedForwardInterfaces = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Non-Docker interfaces allowed to forward IPv4 traffic through Docker's DOCKER-USER chain.";
        };

        trustedForwardInterfaces6 = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Non-Docker interfaces allowed to forward IPv6 traffic through Docker's DOCKER-USER chain.";
        };
      };

      users.users = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule (userArgs: {
            config.extraGroups = lib.mkIf (cfg.enable && cfg.addUserToGroup && (userArgs.config.isAdmin or false)) ["docker"];
          })
        );
      };
    };

    config = lib.mkIf cfg.enable {
      virtualisation.docker = {
        enable = true;
        enableOnBoot = lib.mkDefault false;
        autoPrune.enable = lib.mkDefault true;
      };

      systemd.services.docker-forward-allow = lib.mkIf hasDockerUserRules {
        description = "Configure DOCKER-USER forwarding and LAN egress isolation";
        after = [
          "docker.service"
          "nftables.service"
        ];
        requires = ["docker.service"];
        partOf = ["docker.service"];
        wantedBy = ["docker.service"];
        path = [pkgs.iptables];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script =
          lib.optionalString hasIpv4Rules (
            mkDockerUserRules "iptables" cfg.trustedForwardInterfaces cfg.blockedLanSubnets
          )
          + lib.optionalString hasIpv6Rules ''

            if ip6tables -L DOCKER-USER >/dev/null 2>&1; then
            ${mkDockerUserRules "ip6tables" cfg.trustedForwardInterfaces6 cfg.blockedLanSubnets6}
            fi
          '';
      };

      systemd.services.nftables.serviceConfig.ExecReload = lib.mkIf hasDockerUserRules (
        lib.mkAfter ["-${reloadDockerForward}"]
      );
    };
  };
}
