{config, ...}: let
  mkCommonPackages = pkgs:
    with pkgs; [
      ffmpeg-full
      mpv
    ];
in {
  flake.modules.nixos.desktop = {
    pkgs,
    lib,
    ...
  }: {
    imports = with config.flake.modules.nixos; [
      core

      audio
      bluetooth
      fonts
      gnupg
      networkmanager
      nh
      nix-ld

      discord
      fastfetch
      helium
      kitty
      kopuz
      localsend
      obs
      tailscale
    ];

    environment.systemPackages =
      mkCommonPackages pkgs
      ++ (with pkgs; [
        bubblewrap
        jellyfin-mpv-shim
        ladybird
        libreoffice-qt
        losslesscut
        moonlight-qt
        obsidian
      ])
      ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
        pkgs.nvtop
      ];
  };

  flake.modules.darwin.desktop = {pkgs, ...}: {
    imports = with config.flake.modules.darwin; [
      core

      fonts
      nh

      fastfetch
      kitty
      localsend
    ];

    environment.systemPackages = mkCommonPackages pkgs;

    homebrew.casks = [
      "moonlight"
      "obsidian"
    ];
  };
}
