{
  flake.nixosModules.ly = {...}: {
    services.displayManager.ly = {
      enable = true;
      x11Support = false;
      settings = {
        load = false;
        save = false;
      };
    };

    # services.displayManager.defaultSession = "mango";
    # services.displayManager.autoLogin = {
    #   enable = true;
    #   user = config.user.name;
    # };
  };
}
