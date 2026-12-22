{
  config,
  inputs,
  ...
}: {
  flake.nixosConfigurations.asahi = inputs.nixpkgs.lib.nixosSystem {
    modules =
      [
        config.flake.modules.nixos."hosts/asahi"
        config.flake.modules.nixos."users/toaster"
      ]
      ++ (with config.flake.modules.nixos; [
        desktop
        dev

        fex
        ly
        mangowm
        plymouth
        udiskie

        apple-silicon
        btrfs
      ]);
  };
}
