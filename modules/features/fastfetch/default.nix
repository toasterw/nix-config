{
  inputs,
  config,
  ...
}: let
  mkFastfetch = pkgs: let
    baseSettings = builtins.fromJSON (builtins.readFile ./config.json);
    settings =
      if pkgs.stdenv.hostPlatform.isLinux
      then baseSettings
      else baseSettings // {logo = builtins.removeAttrs baseSettings.logo ["source"];};
  in
    inputs.wrappers.wrappers.fastfetch.wrap {
      inherit pkgs settings;
    };
in {
  flake.modules.generic.fastfetch = {pkgs, ...}: {
    environment.systemPackages = [
      (mkFastfetch pkgs)
    ];
  };

  flake.modules.nixos.fastfetch = config.flake.modules.generic.fastfetch;
  flake.modules.darwin.fastfetch = config.flake.modules.generic.fastfetch;

  perSystem = {pkgs, ...}: {
    packages.fastfetch = mkFastfetch pkgs;
  };
}
