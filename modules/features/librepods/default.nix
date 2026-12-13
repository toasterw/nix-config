{
  inputs,
  moduleWithSystem,
  ...
}: {
  flake.nixosModules.librepods = moduleWithSystem ({self', ...}: {pkgs, ...}: {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isLinux;
        message = "librepods is only supported on Linux.";
      }
    ];

    environment.systemPackages = [
      self'.packages.librepods
    ];
  });

  perSystem = {
    pkgs,
    lib,
    ...
  }: {
    packages = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      librepods = pkgs.librepods.overrideAttrs (_: {
        version = "1.0.4-unstable-${inputs.librepods-src.shortRev or "dirty"}";
        src = inputs.librepods-src;
      });
    };
  };
}
