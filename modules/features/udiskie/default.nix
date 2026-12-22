{inputs, ...}: {
  flake.modules.nixos.udiskie = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.udiskie;
    isPlasma6 = config.services.desktopManager.plasma6.enable;

    udiskiePackage = import ./_package.nix {
      inherit inputs pkgs lib;
      inherit (cfg) fileManager;
    };
  in {
    key = "flake.modules.nixos.udiskie";

    options.udiskie = {
      fileManager = lib.mkOption {
        type = lib.types.str;
        default = "nautilus";
        description = "File manager used by udiskie to open mounted removable drives.";
      };
    };

    config = {
      services.udisks2.enable = true;

      environment.systemPackages = [
        udiskiePackage
      ];

      systemd.user.services.udiskie = lib.mkIf (!isPlasma6) {
        description = "Removable media manager (udiskie)";
        after = ["graphical-session.target"];
        partOf = ["graphical-session.target"];
        wantedBy = ["graphical-session.target"];

        # Inherit the user session PATH (including /run/current-system/sw/bin) so
        # udiskie and the event hook can locate the host's configured file manager.
        path = lib.mkForce [];

        serviceConfig = {
          ExecStart = lib.getExe udiskiePackage;
          Restart = "on-failure";
          RestartSec = 2;
        };
      };
    };
  };
}
