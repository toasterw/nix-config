{
  flake.modules.nixos.docker = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.docker;
    hasForwardIfaces = cfg.trustedForwardInterfaces != [] || cfg.trustedForwardInterfaces6 != [];

    reloadDockerForward = pkgs.writeShellScript "docker-forward-allow-reload" ''
      if ${pkgs.systemd}/bin/systemctl is-active --quiet docker.service; then
        exec ${pkgs.systemd}/bin/systemctl start --no-block docker-forward-allow.service
      fi
    '';

    mkForwardRules = tool: ifaces:
      lib.concatMapStringsSep "\n" (iface: let
        q = lib.escapeShellArg iface;
      in ''
        ${tool} -C DOCKER-USER -i ${q} -j ACCEPT 2>/dev/null \
          || ${tool} -I DOCKER-USER 1 -i ${q} -j ACCEPT
        ${tool} -C DOCKER-USER -o ${q} -m conntrack --ctstate RELATED,ESTABLISHED,DNAT -j ACCEPT 2>/dev/null \
          || ${tool} -I DOCKER-USER 1 -o ${q} -m conntrack --ctstate RELATED,ESTABLISHED,DNAT -j ACCEPT
      '') (lib.reverseList (lib.unique ifaces));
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

      systemd.services.docker-forward-allow = lib.mkIf hasForwardIfaces {
        description = "Allow non-Docker forwarding through DOCKER-USER";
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
          mkForwardRules "iptables" cfg.trustedForwardInterfaces
          + lib.optionalString (cfg.trustedForwardInterfaces6 != []) ''

            if ip6tables -L DOCKER-USER >/dev/null 2>&1; then
            ${mkForwardRules "ip6tables" cfg.trustedForwardInterfaces6}
            fi
          '';
      };

      systemd.services.nftables.serviceConfig.ExecReload = lib.mkIf hasForwardIfaces (
        lib.mkAfter ["-${reloadDockerForward}"]
      );
    };
  };
}
