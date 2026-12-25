{config, ...}: {
  flake.modules.nixos.server = {pkgs, ...}: {
    imports = with config.flake.modules.nixos; [
      core

      networkd
      sops
    ];

    environment.systemPackages = with pkgs; [
      dig
    ];
  };
}
