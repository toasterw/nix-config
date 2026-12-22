{
  flake.modules.nixos.kde = {pkgs, ...}: {
    services.desktopManager.plasma6 = {
      enable = true;
    };

    environment.plasma6.excludePackages = with pkgs.kdePackages; [
      kate
      elisa
      khelpcenter
      plasma-browser-integration
      konsole
      discover
    ];
  };
}
