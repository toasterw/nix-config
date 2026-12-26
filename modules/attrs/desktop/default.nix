{
  config,
  inputs,
  ...
}: {
  flake.modules.nixos.desktop = {
    pkgs,
    lib,
    ...
  }: let
    ladybird = pkgs.callPackage "${inputs.ladybird-pr}/pkgs/by-name/la/ladybird/package.nix" {};
  in {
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
      [
        pkgs.bubblewrap
        pkgs.ffmpeg-full
        pkgs.jellyfin-mpv-shim
        ladybird
        pkgs.libreoffice-qt
        pkgs.losslesscut
        pkgs.moonlight-qt
        pkgs.mpv
        pkgs.obsidian
      ]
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

    environment.systemPackages = with pkgs; [
      ffmpeg-full
      mpv
    ];

    homebrew.casks = [
      "moonlight"
      "obsidian"
    ];
  };
}
