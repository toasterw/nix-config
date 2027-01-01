{
  flake.modules.nixos."hosts/asahi" = {
    networking.hostName = "asahi";
    system.stateVersion = "26.11";

    openssh.allowedSubnets = [
      "192.168.0.0/24"
      "192.168.2.0/24"
      "10.100.0.0/24"
      "fd53:96e2:5169:1::/64"
      "fd53:96e2:5169:3::/64"
      "fd53:96e2:5169:100::/64"
      "fe80::/10"
    ];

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
