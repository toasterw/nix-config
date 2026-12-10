{...}: {
  flake.nixosModules.mangowm = {pkgs, ...}: {
    programs.mango.enable = true;

    environment.systemPackages = [
      pkgs.awww
      pkgs.brightnessctl
      pkgs.cliphist
      pkgs.grim
      pkgs.quickshell
      pkgs.rofi
      pkgs.satty
      pkgs.slurp
      pkgs.sox
      pkgs.swaylock
      pkgs.swaynotificationcenter
      pkgs.swayosd
      pkgs.wl-clipboard
      pkgs.wl-clip-persist
      pkgs.wlr-randr
      pkgs.wlogout
      pkgs.xdg-desktop-portal
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-wlr
    ];

    security.pam.services.swaylock = {};
    environment.sessionVariables.NIXOS_OZONE_WL = "1";
  };
}
