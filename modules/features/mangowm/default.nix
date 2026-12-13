{moduleWithSystem, ...}: {
  flake.nixosModules.mangowm = moduleWithSystem (
    {inputs', ...}: {
      pkgs,
      lib,
      config,
      ...
    }: let
      cfg = config.mangowm;
    in {
      options.mangowm = {
        sourcedFiles = lib.mkOption {
          type = lib.types.listOf lib.types.path;
          default = [];
          description = "Additional MangoWM configuration files to source.";
        };

        extraConfig = lib.mkOption {
          type = lib.types.lines;
          default = "";
          description = "Inline MangoWM configuration appended after sourcedFiles.";
        };

        ddc.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable I2C access for DDC/CI external monitor control.";
        };

        package = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = null;
          description = "Optional MangoWM package override passed into the wrapper.";
        };
      };

      config = {
        programs.mango = {
          enable = true;
          package = inputs'.mango.packages.default.wrap (
            {
              sourcedFiles =
                cfg.sourcedFiles
                ++ lib.optional (cfg.extraConfig != "") (pkgs.writeText "mango-extra.conf" cfg.extraConfig);
            }
            // lib.optionalAttrs (cfg.package != null) {
              inherit (cfg) package;
            }
          );
        };

        services.gnome.gnome-keyring.enable = true;

        services.gvfs.enable = true;

        security.soteria.enable = true;
        security.pam.services.hyprlock = {};

        hardware.i2c.enable = lib.mkIf cfg.ddc.enable true;
        users.users.${config.user.name}.extraGroups = lib.mkIf cfg.ddc.enable [
          "i2c"
        ];

        environment.sessionVariables.NIXOS_OZONE_WL = "1";

        environment.systemPackages = [
          pkgs.nautilus
        ];
      };
    }
  );
}
