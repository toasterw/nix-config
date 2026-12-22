{
  flake.modules.nixos.printing = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.printing;
  in {
    key = "flake.modules.nixos.printing";

    options = {
      printing = {
        networkDiscovery.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable mDNS (Avahi) and AirScan for network printer and scanner discovery.";
        };
      };

      users.users = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule ({config, ...}: {
            config.extraGroups = lib.mkIf config.isNormalUser [
              "scanner"
              "lpadmin"
            ];
          })
        );
      };
    };

    config = {
      services.printing.enable = true;

      hardware.sane = {
        enable = true;
        extraBackends = lib.optional cfg.networkDiscovery.enable pkgs.sane-airscan;
      };

      services.avahi = lib.mkIf cfg.networkDiscovery.enable {
        enable = lib.mkDefault true;
        nssmdns4 = lib.mkDefault true;
        openFirewall = lib.mkDefault true;
      };
    };
  };
}
