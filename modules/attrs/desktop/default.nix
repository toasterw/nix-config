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
        pkgs.losslesscut
        pkgs.moonlight-qt
        pkgs.mpv
        pkgs.obsidian
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
        ladybird
        pkgs.nvtop
      ];
  };

  flake.modules.darwin.desktop = {pkgs, ...}: {
    imports = with config.flake.modules.darwin; [
      core

      fonts
      gnupg
      homebrew
      nh

      discord
      fastfetch
      helium
      kitty
      kopuz
      localsend
      microsoft-office
      obs
      tailscale
    ];

    environment.systemPackages = with pkgs; [
      ffmpeg-full
      ghostty-bin
      keka
      moonlight-qt
      mpv
      obsidian
    ];

    darwin.disableSparkleUpdates = [
      "com.aone.keka"
      "com.kagi.kagimacOS"
      "com.mitchellh.ghostty"
      "com.nuebling.mac-mouse-fix"
      "net.freemacsoft.AppCleaner"
      "pro.betterdisplay.BetterDisplay"
    ];

    homebrew = {
      casks = [
        "appcleaner"
        "betterdisplay"
        "bitwarden"
        "figma"
        "google-gemini"
        "iloader"
        "kde-connect"
        "krita"
        "mac-mouse-fix"
        "macs-fan-control"
        "orion"
        "spotify"
      ];

      masApps = {
        "Infuse" = 1136220934;
        "WireGuard" = 1451685025;
      };
    };
  };
}
