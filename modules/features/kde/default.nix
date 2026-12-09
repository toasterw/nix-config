{
  flake.nixosModules.kde = {pkgs, ...}: {
    services.desktopManager.plasma6 = {
      enable = true;
    };

    environment.plasma6.excludePackages = with pkgs.kdePackages; [
      kate
      kwrited

      elisa
      dragon

      kalk
      kmail
      kontact
      korganizer
      kaddressbook
      kleopatra
      khelpcenter

      plasma-browser-integration

      konsole

      kpat

      discover
    ];

    programs.kdeconnect.enable = true;

    environment.sessionVariables.NIXOS_OZONE_WL = "1";

    security.pam.services.login.kwallet.enable = true;
  };
}
