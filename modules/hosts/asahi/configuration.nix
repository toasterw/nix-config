{
  flake.modules.nixos."hosts/asahi" = {
    networking.hostName = "asahi";
    system.stateVersion = "26.11";

    fex.binfmt.enable = false;

    boot.kernelParams = [
      "apple_dcp.show_notch=1"
    ];

    boot.extraModprobeConfig = ''
      options hid_apple fnmode=2
      options macsmc_hwmon fan_control=1
    '';

    mangowm.sourcedFiles = [./mango.conf];
  };
}
