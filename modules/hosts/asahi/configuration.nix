{...}: {
  flake.nixosModules.asahi-configuration = {pkgs, ...}: {
    user.name = "toaster";
    networking.hostName = "asahi";

    bootloader.canTouchEfiVariables = false;

    hardware.asahi = {
      enable = true;
      peripheralFirmwareDirectory = null;
      setupAsahiSound = true;
    };

    networking.networkmanager.wifi.backend = "iwd";
    networking.wireless.iwd.enable = true;

    services.upower.enable = true;
    services.power-profiles-daemon.enable = true;
  };
}
