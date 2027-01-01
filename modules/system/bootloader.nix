{inputs, ...}: {
  flake.modules.nixos.bootloader = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.bootloader;
  in {
    key = "flake.modules.nixos.bootloader";

    imports = [
      inputs.lanzaboote.nixosModules.lanzaboote
    ];

    options.bootloader = {
      secureBoot = lib.mkEnableOption "Secure Boot";
    };

    config = {
      boot = {
        lanzaboote = lib.mkIf cfg.secureBoot {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
          configurationLimit = lib.mkDefault config.boot.loader.systemd-boot.configurationLimit;
        };

        loader = {
          systemd-boot = {
            enable =
              if cfg.secureBoot
              then lib.mkForce false
              else true;
            configurationLimit = lib.mkDefault 15;
            consoleMode = "auto";
          };

          efi.canTouchEfiVariables = lib.mkDefault true;
        };
      };

      environment.systemPackages = lib.optionals cfg.secureBoot [
        pkgs.sbctl
      ];
    };
  };
}
