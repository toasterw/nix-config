{...}: {
  flake.nixosModules.fonts = {pkgs, ...}: {
    fonts = {
      enableDefaultPackages = true;

      packages = with pkgs; [
        noto-fonts
        nerd-fonts.jetbrains-mono
      ];

      fontconfig.defaultFonts = {
        sansSerif = [
          "Noto Sans"
          "Noto Sans CJK SC"
        ];

        serif = [
          "Noto Serif"
          "Noto Serif CJK SC"
        ];

        monospace = [
          "Noto Sans Mono"
        ];

        emoji = [
          "Noto Color Emoji"
        ];
      };
    };
  };
}
