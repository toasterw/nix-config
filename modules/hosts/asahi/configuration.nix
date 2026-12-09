{...}: {
  flake.nixosModules.asahi-configuration = {pkgs, ...}: {
    user.name = "toaster";
    networking.hostName = "asahi";

    bootloader.canTouchEfiVariables = false;

    hardware.asahi = {
      enable = true;
      peripheralFirmwareDirectory = null;
      setupAsahiSound = true;
      avd = {
        codecs = ["all"];
        vaapi-support = true;
      };
    };

    hardware.sensor.iio.enable = true;

    boot.extraModprobeConfig = ''
      options hid_apple fnmode=2
      options macsmc_hwmon fan_control=1
    '';

    networking.networkmanager.wifi.backend = "iwd";
    networking.wireless.iwd.enable = true;

    services.upower.enable = true;
    services.power-profiles-daemon.enable = true;

    helium.extraFlags = {
      "--disable-features" = "WaylandFractionalScaleV1";
    };
  };
}
