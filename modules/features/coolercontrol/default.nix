{
  inputs,
  moduleWithSystem,
  ...
}: {
  flake.nixosModules.coolercontrol = moduleWithSystem (
    {self', ...}: {
      pkgs,
      ...
    }: {
      nixpkgs.overlays = [
        (final: prev: {
          coolercontrol =
            prev.coolercontrol
            // {
              coolercontrol-gui = self'.packages.coolercontrol;
            };
        })
      ];

      programs.coolercontrol.enable = true;

      environment.systemPackages = [
        pkgs.liquidctl
        pkgs.lm_sensors
      ];
    }
  );

  perSystem = {pkgs, ...}: {
    packages.coolercontrol = inputs.wrappers.lib.wrapPackage {
      inherit pkgs;
      package = pkgs.coolercontrol.coolercontrol-gui;
      runtimePkgs = [
        pkgs.liquidctl
        pkgs.lm_sensors
      ];
    };
  };
}
