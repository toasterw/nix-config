{
  inputs,
  config,
  ...
}: let
  mkKitty = pkgs:
    inputs.wrappers.wrappers.kitty.wrap {
      inherit pkgs;
      font.name = "JetBrainsMono Nerd Font";
      font.size = 12;
      themeFile = "rose-pine";
      settings.update_check_interval = 0;
      buildCommand.wrapKittyApp = pkgs.lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        after = [
          "symlinkScript"
          "makeWrapper"
        ];
        data = ''
          rm -f "$out/Applications/kitty.app/Contents/MacOS/kitty"
          install -m 0755 "$out/bin/kitty" "$out/Applications/kitty.app/Contents/MacOS/kitty"
        '';
      };
    };
in {
  flake.modules.generic.kitty = {pkgs, ...}: {
    environment.systemPackages = [
      (mkKitty pkgs)
    ];
  };

  flake.modules.nixos.kitty = config.flake.modules.generic.kitty;
  flake.modules.darwin.kitty = config.flake.modules.generic.kitty;

  perSystem = {pkgs, ...}: {
    packages.kitty = mkKitty pkgs;
  };
}
