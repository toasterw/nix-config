{
  config,
  inputs,
  ...
}: {
  flake.nixosConfigurations.nixos = inputs.nixpkgs.lib.nixosSystem {
    modules =
      (builtins.attrValues config.hosts.nixos)
      ++ (with config.flake.nixosModules; [
        desktop
        dev
        gaming

        cachyos-eac
        coolercontrol
        sunshine

        btrfs
        nvidia
      ]);
  };
}
