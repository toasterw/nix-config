{moduleWithSystem, ...}: {
  flake.nixosModules.mangowm = moduleWithSystem ({inputs', ...}: {
    pkgs,
    config,
    ...
  }: let
    host = config.networking.hostName;
    deviceConfig =
      if host == "asahi"
      then [./asahi.conf]
      else if host == "nixos"
      then [./nixos.conf]
      else [];
  in {
    programs.mango = {
      enable = true;
      package = inputs'.mango.packages.default.wrap {
        sourcedFiles = deviceConfig;
      };
    };

    services.gnome.gnome-keyring.enable = true;

    security.soteria.enable = true;
    security.pam.services.hyprlock = {};

    hardware.i2c.enable = true;
    users.users.${config.user.name}.extraGroups = [
      "i2c"
    ];

    environment.systemPackages = [
      pkgs.pwvucontrol
      pkgs.nautilus
    ];
  });
}
