{self, ...}: let
  imports = with self.nixosModules; [
    core

    audio
    bluetooth
    fonts

    discord
    fastfetch
    helium
    kitty
    kopuz
    localsend
    ly
    mangowm
    obs
    tailscale
    udiskie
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
      losslesscut
      mpv
      nvtop
      obsidian
    ];
  };
}
