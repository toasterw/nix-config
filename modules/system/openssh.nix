{...}: {
  flake.nixosModules.openssh = {config, ...}: {
    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        X11Forwarding = false;
        AllowUsers = [config.user.name];
      };
    };

    users.users.${config.user.name}.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJwGT9N2G1KYZYF3Xo9GhMQeyy6fbuhBfrlI6Ek3MD/f"
    ];
  };
}
