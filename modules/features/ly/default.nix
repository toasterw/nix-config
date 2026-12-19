{
  flake.nixosModules.ly = {...}: {
    services.displayManager.ly = {
      enable = true;
      x11Support = false;
    };

    # services.displayManager.defaultSession = "mango";
    # services.displayManager.autoLogin = {
    #   enable = true;
    #   user = config.user.name;
    # };
  };
}
