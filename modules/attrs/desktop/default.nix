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
      fonts
      networkmanager
      nh

      discord
      fastfetch
      helium
      kitty
      kopuz
      obs
      tailscale
    ];

    hardware.bluetooth = {
      enable = true;
      powerOnBoot = true;
    };

    openssh.allowedSubnets = lib.mkDefault [
      "192.168.0.0/24"
      "192.168.2.0/24"
      "10.100.0.0/24"
      "fe80::/10"
    ];

    programs.gnupg.agent.enable = true;

    programs.localsend = {
      enable = true;
      openFirewall = lib.mkDefault true;
    };

    programs.nix-ld.enable = true;

    environment.sessionVariables.NIXOS_OZONE_WL = "1";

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
    ];

    environment.systemPackages = mkCommonPackages pkgs;

    homebrew = {
      enable = true;
      casks = [
        "localsend"
        "moonlight"
        "obsidian"
      ];
    };
  };
}
