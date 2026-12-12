{...}: {
  flake.nixosModules.asahi-configuration = {...}: {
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

    boot.kernelParams = [
      "apple_dcp.show_notch=1"
    ];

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

    nixpkgs.overlays = [
      (final: prev: {
        wlroots_0_20 = prev.wlroots_0_20.overrideAttrs (old: {
          postPatch =
            (old.postPatch or "")
            + ''
              substituteInPlace types/output/output.c \
                --replace-fail ".render_format = DRM_FORMAT_XRGB8888," \
                               ".render_format = DRM_FORMAT_ARGB8888,"
            '';
        });
      })
    ];

    environment.sessionVariables.WLR_RENDERER_ALLOW_SOFTWARE = "1";
  };
}
