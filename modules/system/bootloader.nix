{inputs, ...}: {
  flake.nixosModules.bootloader = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.bootloader;
    useLanzaboote = cfg.backend == "systemd-boot" && cfg.secureBoot;
  in {
    imports = [
      inputs.lanzaboote.nixosModules.lanzaboote
    ];

    options.bootloader = {
      backend = lib.mkOption {
        type = lib.types.enum [
          "systemd-boot"
          "limine"
        ];
        default = "systemd-boot";
        description = "Bootloader backend to use.";
      };

      secureBoot = lib.mkEnableOption "Secure Boot";

      canTouchEfiVariables = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether the bootloader installation may modify EFI NVRAM variables.";
      };

      configurationLimit = lib.mkOption {
        type = lib.types.int;
        default = 15;
        description = "Maximum number of generations to keep in the boot menu.";
      };
    };

    config = {
      boot = {
        lanzaboote = lib.mkIf useLanzaboote {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
          configurationLimit = cfg.configurationLimit;
        };

        loader = {
          systemd-boot = lib.mkIf (cfg.backend == "systemd-boot") {
            enable =
              if cfg.secureBoot
              then lib.mkForce false
              else true;
            configurationLimit = cfg.configurationLimit;
          };

          limine = lib.mkIf (cfg.backend == "limine") {
            enable = true;
            maxGenerations = cfg.configurationLimit;
            secureBoot.enable = cfg.secureBoot;
          };

          efi.canTouchEfiVariables = cfg.canTouchEfiVariables;
        };
      };

      environment.systemPackages = lib.optionals cfg.secureBoot [
        pkgs.sbctl
      ];
    };
  };
}
