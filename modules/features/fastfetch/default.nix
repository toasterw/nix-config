{
  inputs,
  moduleWithSystem,
  ...
}: {
  flake.nixosModules.fastfetch = moduleWithSystem ({self', ...}: {
    environment.systemPackages = [
      self'.packages.fastfetch
    ];
  });

  perSystem = {pkgs, ...}: {
    packages.fastfetch = inputs.wrappers.wrappers.fastfetch.wrap {
      inherit pkgs;
      settings = builtins.fromJSON (builtins.readFile ./config.json);
    };
  };
}
