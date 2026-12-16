{
  flake.nixosModules.ly = {...}: {
    services.displayManager.ly = {
      enable = true;
      x11Support = false;
      settings = {
        # Workaround for upstream nixpkgs bug where ly.nix references removed finalConfig.tty
        tty = 1;
      };
    };

    # services.displayManager.defaultSession = "mango";
    # services.displayManager.autoLogin = {
    #   enable = true;
    #   user = config.user.name;
    # };
  };
}
