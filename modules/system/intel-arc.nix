{
  flake.modules.nixos.intel-arc = {pkgs, ...}: {
    hardware = {
      enableRedistributableFirmware = true;
      graphics = {
        enable = true;
        extraPackages = with pkgs; [
          intel-compute-runtime
          intel-media-driver
          vpl-gpu-rt
        ];
      };
    };

    systemd.globalEnvironment.LIBVA_DRIVER_NAME = "iHD";

    environment = {
      sessionVariables.LIBVA_DRIVER_NAME = "iHD";
      systemPackages = with pkgs; [
        intel-gpu-tools
        libva-utils
      ];
    };
  };
}
