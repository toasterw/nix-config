{inputs, ...}: {
  flake.modules.nixos.sops = {
    lib,
    pkgs,
    ...
  }: {
    imports = [
      inputs.sops-nix.nixosModules.sops
    ];

    sops.age.generateKey = lib.mkDefault false;

    environment.systemPackages = with pkgs; [
      age
      sops
      ssh-to-age
    ];
  };
}
