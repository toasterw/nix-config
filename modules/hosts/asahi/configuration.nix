{
  hosts.asahi.configuration = {pkgs, ...}: let
    patchedWlroots = pkgs.wlroots_0_20.overrideAttrs (old: {
      postPatch =
        (old.postPatch or "")
        + ''
          substituteInPlace types/output/output.c \
            --replace-fail ".render_format = DRM_FORMAT_XRGB8888," \
                           ".render_format = DRM_FORMAT_ARGB8888,"
        '';
    });

    patchedMango = pkgs.mango.override {
      wlroots_0_20 = patchedWlroots;
      scenefx = pkgs.scenefx.override {
        wlroots_0_20 = patchedWlroots;
      };
    };
  in {
    networking.hostName = "asahi";
    system.stateVersion = "26.11";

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

    boot.kernelParams = [
      "apple_dcp.show_notch=1"
    ];

    boot.extraModprobeConfig = ''
      options hid_apple fnmode=2
      options macsmc_hwmon fan_control=1
    '';

    networking.networkmanager.wifi.backend = "iwd";

    services.upower.enable = true;
    services.power-profiles-daemon.enable = true;

    helium.disableFeatures = ["WaylandFractionalScaleV1"];

    mangowm = {
      sourcedFiles = [./mango.conf];
      package = patchedMango;
    };

    environment.sessionVariables.WLR_RENDERER_ALLOW_SOFTWARE = "1";
  };
}
