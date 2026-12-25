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
}
