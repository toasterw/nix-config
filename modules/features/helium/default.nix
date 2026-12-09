{inputs, ...}: let
  mkHelium = {
    pkgs,
    extraFlags ? {},
  }:
    inputs.wrappers.lib.wrapPackage {
      inherit pkgs;
      package = inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default;
      flagSeparator = "=";
      flags = extraFlags;
    };
in {
  flake.nixosModules.helium = {
    pkgs,
    lib,
    config,
    ...
  }: {
    options.helium.extraFlags = lib.mkOption {
      type = lib.types.attrsOf (lib.types.oneOf [lib.types.str lib.types.bool]);
      default = {};
      description = "Extra CLI flags passed to the Helium wrapper.";
    };

    config.environment.systemPackages = [
      (mkHelium {
        inherit pkgs;
        inherit (config.helium) extraFlags;
      })
    ];
  };

  perSystem = {pkgs, ...}: {
    packages.helium = mkHelium {inherit pkgs;};
  };
}
