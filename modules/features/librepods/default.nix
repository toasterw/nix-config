{inputs, ...}: let
  mkLibrepods = pkgs:
    pkgs.librepods.overrideAttrs (_: {
      version = "1.0.4-unstable-${inputs.librepods-src.shortRev or "dirty"}";
      src = inputs.librepods-src;
    });
in {
  flake.modules.nixos.librepods = {pkgs, ...}: {
    environment.systemPackages = [
      (mkLibrepods pkgs)
    ];
  };

  perSystem = {
    pkgs,
    lib,
    ...
  }: {
    packages = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      librepods = mkLibrepods pkgs;
    };
  };
}
