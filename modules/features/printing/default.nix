{
  flake.nixosModules.printing = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.printing;
  in {
    options.printing = {
      drivers = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [pkgs.cnijfilter2];
        description = "CUPS printer driver packages.";
      };

      networkDiscovery.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable mDNS (Avahi) and AirScan for network printer and scanner discovery.";
      };
    };

    config = {
      services.printing = {
        enable = true;
        drivers = cfg.drivers;
      };

      hardware.sane = {
        enable = true;
        extraBackends = lib.optional cfg.networkDiscovery.enable pkgs.sane-airscan;
      };

      services.avahi = lib.mkIf cfg.networkDiscovery.enable {
        enable = lib.mkDefault true;
        nssmdns4 = lib.mkDefault true;
        openFirewall = lib.mkDefault true;
      };

      users.users.${config.user.name}.extraGroups = [
        "scanner"
        "lpadmin"
      ];
    };
  };
}
