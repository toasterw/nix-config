{
  flake.modules.nixos.btop = {
    pkgs,
    lib,
    config,
    ...
  }: let
    hasNvidia = lib.elem "nvidia" config.services.xserver.videoDrivers;
  in {
    environment.systemPackages = [
      (
        if hasNvidia
        then pkgs.btop-cuda
        else pkgs.btop
      )
    ];
  };

  flake.modules.darwin.btop = {pkgs, ...}: {
    environment.systemPackages = [pkgs.btop];
  };
}
