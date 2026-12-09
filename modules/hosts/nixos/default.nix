{
  self,
  inputs,
  ...
}: {
  flake.nixosConfigurations.nixos = inputs.nixpkgs.lib.nixosSystem {
    modules = with self.nixosModules; [
      nixos-configuration
      nixos-filesystems
      nixos-hardware

      desktop
      dev
      gaming

      coolercontrol
      obs
      sunshine

      nvidia
      cachyos-eac
    ];
  };
}
