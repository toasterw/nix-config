{
  self,
  inputs,
  ...
}: {
  flake.nixosConfigurations.asahi = inputs.nixpkgs.lib.nixosSystem {
    modules = with self.nixosModules; [
      inputs.nixos-apple-silicon.nixosModules.apple-silicon-support

      asahi-configuration
      asahi-filesystems
      asahi-hardware

      desktop
      dev
      fex
    ];
  };
}
