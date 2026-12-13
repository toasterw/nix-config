{inputs, ...}: let
  mkEpicGamesLauncher = {
    pkgs,
    nvidia ? false,
  }:
    inputs.wrappers.lib.wrapPackage {
      inherit pkgs;
      package = pkgs.epic-games-launcher;
      # Prevent Fortnite crashing on Nvidia (EGL lacks per-game env vars).
      env =
        if nvidia
        then {VKD3D_DISABLE_EXTENSIONS = "VK_NV_raw_access_chains";}
        else {};
    };
in {
  perSystem = {
    pkgs,
    lib,
    ...
  }: {
    packages = lib.optionalAttrs (pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux) {
      epic-games-launcher = mkEpicGamesLauncher {inherit pkgs;};
    };
  };

  flake.nixosModules.gaming = {
    pkgs,
    lib,
    config,
    ...
  }: {
    environment.systemPackages = [
      (mkEpicGamesLauncher {
        inherit pkgs;
        nvidia = lib.elem "nvidia" config.services.xserver.videoDrivers;
      })
      pkgs.lutris
      pkgs.mangohud
      pkgs.owmods-gui
      pkgs.prismlauncher
      pkgs.protonup-qt
      pkgs.wineWow64Packages.stable
      pkgs.winetricks
    ];

    programs.moonlight-qt.enable = true;

    programs.steam = {
      enable = true;
      remotePlay.openFirewall = false;
      dedicatedServer.openFirewall = false;
      localNetworkGameTransfers.openFirewall = true;
      protontricks.enable = true;
    };

    programs.gamescope = {
      enable = true;
      enableWsi = true;
      capSysNice = true;
    };
  };
}
