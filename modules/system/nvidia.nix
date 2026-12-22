{inputs, ...}: {
  flake.modules.nixos.nvidia = {
    pkgs,
    lib,
    config,
    ...
  }: let
    nvidiaVaapiDriver = pkgs.nvidia-vaapi-driver.overrideAttrs (_: {
      version = "0.0.18-unstable-${inputs.nvidia-vaapi-driver-src.shortRev or "dirty"}";
      src = inputs.nvidia-vaapi-driver-src;
    });
  in {
    services.sunshine.package = lib.mkIf config.services.sunshine.enable (
      lib.mkDefault (
        pkgs.sunshine.override {
          cudaSupport = true;
          cudaPackages = pkgs.cudaPackages;
        }
      )
    );

    programs.obs-studio.package = lib.mkIf config.programs.obs-studio.enable (
      lib.mkDefault (
        pkgs.obs-studio.override {
          cudaSupport = true;
        }
      )
    );

    hardware = {
      graphics = {
        enable = true;
        enable32Bit = pkgs.stdenv.hostPlatform.isx86_64;
        extraPackages = [nvidiaVaapiDriver];
      };

      nvidia = {
        powerManagement.enable = true;
        videoAcceleration = false;

        open = lib.mkDefault true;

        package = lib.mkDefault config.boot.kernelPackages.nvidiaPackages.latest;
      };

      nvidia-container-toolkit.enable =
        config.virtualisation.docker.enable || config.virtualisation.podman.enable;
    };

    services.xserver.videoDrivers = ["nvidia"];

    environment.sessionVariables = {
      __GLX_VENDOR_LIBRARY_NAME = "nvidia";
      LIBVA_DRIVER_NAME = "nvidia";
      NVD_BACKEND = "direct";
    };
  };
}
