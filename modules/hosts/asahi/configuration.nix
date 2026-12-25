{
  flake.modules.nixos."hosts/asahi" = {config, ...}: {
    networking.hostName = "asahi";
    system.stateVersion = "26.11";

    openssh = {
      allowedInterfaces = [config.services.tailscale.interfaceName];
      allowedSubnets = [
        "100.64.0.0/10"
        "fd7a:115c:a1e0::/48"
      ];
    };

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
