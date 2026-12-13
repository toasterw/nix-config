{
  flake.nixosModules.kde = {
    pkgs,
    lib,
    ...
  }: {
    services.desktopManager.plasma6 = {
      enable = true;
    };

    programs.kde-pim.enable = false;

    environment.plasma6.excludePackages = with pkgs.kdePackages; [
      kate
      elisa
      khelpcenter
      plasma-browser-integration
      konsole
      discover
    ];

    programs.kdeconnect.enable = lib.mkDefault false;

    environment.sessionVariables.NIXOS_OZONE_WL = "1";
  };
}
