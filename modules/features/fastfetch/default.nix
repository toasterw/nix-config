{moduleWithSystem, ...}: {
  flake.nixosModules.fastfetch = moduleWithSystem ({self', ...}: {
    environment.systemPackages = [
      self'.packages.fastfetch
    ];
  });

  perSystem = {inputs', ...}: {
    packages.fastfetch = inputs'.fastfetch.packages.default;
  };
}
