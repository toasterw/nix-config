{...}: {
  flake.nixosModules.nh = {config, ...}: {
    programs.nh = {
      enable = true;
      flake = config.user.flakePath;
      clean = {
        enable = true;
        extraArgs = "--keep-since 14d --keep 10";
      };
    };
  };
}
