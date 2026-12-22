{inputs, ...}: {
  flake.modules.nixos.apple-silicon = {
    lib,
    config,
    ...
  }: {
    imports = [
      inputs.nixos-apple-silicon.nixosModules.apple-silicon-support
    ];

    hardware.asahi = {
      enable = true;
      peripheralFirmwareDirectory = lib.mkDefault null;
      setupAsahiSound = lib.mkDefault true;
      avd = {
        codecs = lib.mkDefault ["all"];
        vaapi-support = lib.mkDefault true;
      };
    };

    hardware.sensor.iio.enable = lib.mkDefault true;

    networking.networkmanager.wifi.backend =
      lib.mkIf config.networking.networkmanager.enable (lib.mkDefault "iwd");

    services.upower.enable = lib.mkDefault true;
    services.power-profiles-daemon.enable = lib.mkDefault true;

    boot.loader.efi.canTouchEfiVariables = lib.mkOverride 900 false;

    environment.sessionVariables.WLR_RENDERER_ALLOW_SOFTWARE = lib.mkDefault "1";
  };
}
