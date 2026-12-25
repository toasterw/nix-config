{config, ...}: let
  inherit (config.flake.modules.nixos) firewall;
in {
  flake.modules.nixos.openssh = {
    lib,
    config,
    ...
  }: let
    cfg = config.openssh;
    hasAllowedSubnets = cfg.allowedSubnets != [];
    sshUsers = builtins.attrNames (
      lib.filterAttrs (
        _: u:
          (u.openssh.authorizedKeys.keys or [])
          != []
          || (u.openssh.authorizedKeys.keyFiles or []) != []
      )
      config.users.users
    );
  in {
    key = "flake.modules.nixos.openssh";

    imports = [firewall];

    options.openssh = {
      allowedSubnets = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "CIDR subnets allowed to reach OpenSSH ports; when non-empty, disables global openFirewall and emits nftables input rules.";
      };

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Optional input interfaces scoping OpenSSH nftables subnetRules via iifname.";
      };
    };

    config = {
      assertions = [
        {
          assertion = cfg.allowedInterfaces == [] || hasAllowedSubnets;
          message = "openssh.allowedInterfaces requires openssh.allowedSubnets to be non-empty.";
        }
      ];

      services.openssh = {
        enable = true;
        openFirewall =
          if hasAllowedSubnets
          then lib.mkForce false
          else lib.mkDefault true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "no";
          AllowUsers = lib.mkIf (sshUsers != []) sshUsers;
        };
      };

      firewall.subnetRules = lib.optional hasAllowedSubnets {
        interfaces = cfg.allowedInterfaces;
        subnets = cfg.allowedSubnets;
        tcpPorts = config.services.openssh.ports;
      };
    };
  };
}
