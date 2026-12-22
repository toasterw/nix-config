{
  flake.modules.nixos.ios = {pkgs, ...}: {
    # Note: services.usbmuxd adds a udev rule matching all idVendor=05ac (Apple)
    # USB devices and triggers them on boot; avoid enabling blindly on Apple Silicon (asahi).
    services.usbmuxd = {
      enable = true;
    };

    programs.fuse.enable = true;

    environment.systemPackages = [
      pkgs.libimobiledevice
      pkgs.ifuse
    ];
  };
}
