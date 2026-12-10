{self, ...}: let
  imports = with self.nixosModules; [
    core

    audio
    bluetooth
    fonts

    coolercontrol
    discord
    fastfetch
    helium
    kde
    kitty
    kopuz
    ly
    mangowm
    obs
    tailscale
    zed
  ];
in {
  flake.nixosModules.desktop = {pkgs, ...}: {
    inherit imports;

    environment.systemPackages = with pkgs; [
      bubblewrap
      ffmpeg-full
      jellyfin-mpv-shim
      ladybird
      libreoffice-qt
      localsend
      losslesscut
      mpv
      nvtop
      obsidian
    ];
  };
}
