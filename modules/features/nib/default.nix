{
  config,
  moduleWithSystem,
  ...
}: {
  flake.modules.generic.nib = moduleWithSystem ({inputs', ...}: {
    environment.systemPackages = [
      inputs'.nib.packages.default
    ];
  });

  flake.modules.nixos.nib = config.flake.modules.generic.nib;
  flake.modules.darwin.nib = config.flake.modules.generic.nib;

  perSystem = {inputs', ...}: {
    packages.nib = inputs'.nib.packages.default;
  };
}
