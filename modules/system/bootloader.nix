{inputs, ...}: {
  flake.nixosModules.bootloader = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.bootloader;
  in {
    imports = [
      inputs.lanzaboote.nixosModules.lanzaboote
    ];

    options.bootloader = {
      secureBoot = lib.mkEnableOption "Secure Boot via Lanzaboote";

      canTouchEfiVariables = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether the bootloader installation may modify EFI NVRAM variables.";
      };
    };

    config = {
      boot = {
        lanzaboote = lib.mkIf cfg.secureBoot {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
        };

        loader = {
          systemd-boot.enable =
            if cfg.secureBoot
            then lib.mkForce false
            else true;

          efi.canTouchEfiVariables = cfg.canTouchEfiVariables;
        };
      };

      environment.systemPackages = lib.optionals cfg.secureBoot [
        pkgs.sbctl
      ];
    };
  };
}
