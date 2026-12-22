let
  mkFontPackages = pkgs:
    with pkgs; [
      noto-fonts
      nerd-fonts.jetbrains-mono
    ];
in {
  flake.modules.nixos.fonts = {pkgs, ...}: {
    fonts = {
      enableDefaultPackages = true;

      packages = mkFontPackages pkgs;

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

  flake.modules.darwin.fonts = {pkgs, ...}: {
    fonts.packages = mkFontPackages pkgs;
  };
}
