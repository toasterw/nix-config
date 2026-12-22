{
  flake.modules.nixos."users/admin" = {lib, ...}: {
    primaryUser = lib.mkDefault "admin";

    users.users.admin = {
      isNormalUser = true;
      isAdmin = true;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJwGT9N2G1KYZYF3Xo9GhMQeyy6fbuhBfrlI6Ek3MD/f"
      ];
    };
  };
}
