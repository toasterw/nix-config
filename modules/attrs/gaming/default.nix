{config, ...}: {
  flake.modules.nixos.gaming = {pkgs, ...}: {
    imports = with config.flake.modules.nixos; [
      epic-games-launcher
      steam
    ];

    environment.systemPackages = with pkgs; [
      lutris
      mangohud
      owmods-gui
      prismlauncher
      protonup-qt
      wineWow64Packages.stable
      winetricks
    ];
  };

  flake.modules.darwin.gaming = {pkgs, ...}: {
    imports = with config.flake.modules.darwin; [
      homebrew
    ];

    environment.systemPackages = with pkgs; [
      prismlauncher
    ];

    darwin.disableSparkleUpdates = [
      "org.prismlauncher.PrismLauncher"
    ];

    homebrew = {
      casks = [
        "steam"
      ];

      masApps = {
        "Steam Link" = 1246969117;
      };
    };
  };
}
