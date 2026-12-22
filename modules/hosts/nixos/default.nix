{
  config,
  inputs,
  ...
}: {
  flake.nixosConfigurations.nixos = inputs.nixpkgs.lib.nixosSystem {
    modules =
      [
        config.flake.modules.nixos."hosts/nixos"
        config.flake.modules.nixos."users/toaster"
      ]
      ++ (with config.flake.modules.nixos; [
        desktop
        dev
        gaming

        cachyos-eac
        coolercontrol
        ly
        mangowm
        sops
        sunshine
        udiskie
        wings

        btrfs
        nvidia
      ]);
  };
}
