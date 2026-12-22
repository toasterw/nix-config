{
  config,
  inputs,
  ...
}: {
  flake.modules.nixos.server = {
    pkgs,
    lib,
    ...
  }: {
    imports = with config.flake.modules.nixos; [
      core

      networkd
      sops
    ];

    nix.registry.nixpkgs.flake = lib.mkForce inputs.nixpkgs-stable;

    environment.systemPackages = with pkgs; [
      dig
    ];
  };
}
