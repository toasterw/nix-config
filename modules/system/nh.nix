{config, ...}: {
  flake.modules.generic.nh = {
    lib,
    config,
    ...
  }: let
    primary =
      if config ? primaryUser
      then config.primaryUser
      else config.system.primaryUser or null;
  in {
    programs.nh = {
      enable = true;
      flake = lib.mkIf (primary != null) (lib.mkDefault "${config.users.users.${primary}.home}/nix-config");
      clean = {
        enable = true;
        extraArgs = "--keep-since 14d --keep 10";
      };
    };
  };

  flake.modules.nixos.nh = {
    imports = with config.flake.modules; [
      generic.nh
      nixos.users
    ];
  };

  flake.modules.darwin.nh = {
    imports = with config.flake.modules; [
      generic.nh
      darwin.users
    ];
  };
}
