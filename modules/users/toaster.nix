{
  flake.modules.nixos."users/toaster" = {lib, ...}: {
    primaryUser = lib.mkDefault "toaster";

    users.users.toaster = {
      isNormalUser = true;
      isAdmin = true;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJwGT9N2G1KYZYF3Xo9GhMQeyy6fbuhBfrlI6Ek3MD/f"
      ];
    };
  };
}
