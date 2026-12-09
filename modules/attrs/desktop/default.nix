{self, ...}: let
  imports = with self.nixosModules; [
    core

    audio
    bluetooth
    fonts

    discord
    fastfetch
    helium
    kde
    kitty
    kopuz
    ly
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
      libreoffice
      localsend
      losslesscut
      mpv
      nvtop
      obsidian
    ];
  };
}
