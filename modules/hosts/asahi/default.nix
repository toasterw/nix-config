{
  config,
  inputs,
  ...
}: {
  flake.nixosConfigurations.asahi = inputs.nixpkgs.lib.nixosSystem {
    modules =
      (builtins.attrValues config.hosts.asahi)
      ++ (with config.flake.nixosModules; [
        inputs.nixos-apple-silicon.nixosModules.apple-silicon-support

        desktop
        dev

        fex
        plymouth

        btrfs
      ]);
  };
}
