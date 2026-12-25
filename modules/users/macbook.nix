{inputs, ...}: let
  user = (import inputs.private).macbookUser;
in {
  flake.modules.darwin."users/macbook" = {lib, ...}: {
    system.primaryUser = lib.mkDefault user;
    users.users.${user} = {};
  };
}
