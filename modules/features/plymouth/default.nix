{
  flake.modules.nixos.plymouth = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.plymouth;
    customTheme = pkgs.callPackage ./_theme.nix {};
  in {
    key = "flake.modules.nixos.plymouth";

    options.plymouth = {
      useCustomTheme = lib.mkEnableOption "custom spinning NixOS Plymouth theme";

      useSimpledrm = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Use simpledrm immediately instead of waiting for DeviceTimeout.";
      };
    };

    config.boot = {
      plymouth = {
        enable = true;
        theme = lib.mkIf cfg.useCustomTheme "nixos";
        themePackages = lib.optionals cfg.useCustomTheme [customTheme];
      };

      initrd.systemd.services.plymouth-start.after = [
        "systemd-modules-load.service"
      ];

      consoleLogLevel = lib.mkDefault 3;
      kernelParams =
        [
          "quiet"
          "rd.udev.log_level=3"
          "rd.systemd.show_status=auto"
        ]
        ++ lib.optional cfg.useSimpledrm "plymouth.use-simpledrm";

      loader.timeout = lib.mkDefault 0;
    };
  };
}
