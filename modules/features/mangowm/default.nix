{moduleWithSystem, ...}: {
  flake.modules.nixos.mangowm = moduleWithSystem (
    {inputs', ...}: {
      pkgs,
      lib,
      config,
      ...
    }: let
      cfg = config.mangowm;
      isAsahi = config.hardware.asahi.enable or false;

      asahiPatchedWlroots = pkgs.wlroots_0_20.overrideAttrs (old: {
        postPatch =
          (old.postPatch or "")
          + ''
            substituteInPlace types/output/output.c \
              --replace-fail ".render_format = DRM_FORMAT_XRGB8888," \
                             ".render_format = DRM_FORMAT_ARGB8888,"
          '';
      });

      asahiPatchedMango = pkgs.mango.override {
        wlroots_0_20 = asahiPatchedWlroots;
        scenefx = pkgs.scenefx.override {
          wlroots_0_20 = asahiPatchedWlroots;
        };
      };

      effectivePackage =
        if cfg.package != null
        then cfg.package
        else if isAsahi
        then asahiPatchedMango
        else null;
    in {
      key = "flake.modules.nixos.mangowm";

      options = {
        mangowm = {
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

        users.users = lib.mkOption {
          type = lib.types.attrsOf (
            lib.types.submodule (userArgs: {
              config.extraGroups = lib.mkIf (cfg.ddc.enable && userArgs.config.isNormalUser) ["i2c"];
            })
          );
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
            // lib.optionalAttrs (effectivePackage != null) {
              package = effectivePackage;
            }
          );
        };

        services.gnome.gnome-keyring.enable = true;

        services.gvfs.enable = true;

        security.soteria.enable = true;
        # Required by hyprlock bundled inside inputs'.mango.
        security.pam.services.hyprlock = {};

        hardware.i2c.enable = lib.mkIf cfg.ddc.enable true;

        environment = {
          sessionVariables.NIXOS_OZONE_WL = "1";
          systemPackages = [
            pkgs.nautilus
          ];
        };
      };
    }
  );
}
