{self, ...}: let
  imports = with self.nixosModules; [
    bootloader
    locale
    network
    nh
    nix
    openssh
    user

    git
    gpg
    iperf3
    zsh
  ];
in {
  flake.nixosModules.core = {
    pkgs,
    lib,
    config,
    ...
  }: {
    inherit imports;

    environment.systemPackages = with pkgs; [
      (
        if lib.elem "nvidia" config.services.xserver.videoDrivers
        then btop-cuda
        else btop
      )
      dysk
      file
      unzip
      zip
    ];
  };
}
