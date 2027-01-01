{
  inputs,
  moduleWithSystem,
  ...
}: {
  flake.modules.nixos.helium = moduleWithSystem (
    {inputs', ...}: {
      pkgs,
      lib,
      config,
      ...
    }: let
      cfg = config.helium;
      enabledFeatures = lib.unique (
        builtins.filter (s: s != "") (lib.concatMap (lib.splitString ",") cfg.enableFeatures)
      );
      disabledFeatures = lib.unique (
        builtins.filter (s: s != "") (lib.concatMap (lib.splitString ",") cfg.disableFeatures)
      );
      mergedFlags =
        cfg.extraFlags
        // lib.optionalAttrs (enabledFeatures != []) {
          "--enable-features" = lib.concatStringsSep "," enabledFeatures;
        }
        // lib.optionalAttrs (disabledFeatures != []) {
          "--disable-features" = lib.concatStringsSep "," disabledFeatures;
        };
    in {
      key = "flake.modules.nixos.helium";

      options.helium = {
        enableFeatures = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Chromium features merged into --enable-features for Helium.";
        };

        disableFeatures = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Chromium features merged into --disable-features for Helium.";
        };

        extraFlags = lib.mkOption {
          type = lib.types.attrsOf (lib.types.oneOf [lib.types.str lib.types.bool]);
          default = {};
          description = "Extra CLI flags passed to the Helium wrapper.";
        };
      };

      config = {
        helium = lib.mkMerge [
          (lib.mkIf (lib.elem "nvidia" config.services.xserver.videoDrivers) {
            enableFeatures = [
              "WaylandWindowDecorations"
              "VaapiOnNvidiaGPUs"
              "VaapiIgnoreDriverChecks"
              "AcceleratedVideoDecodeLinuxGL"
              "AcceleratedVideoDecodeLinuxZeroCopyGL"
            ];
            extraFlags."--ignore-gpu-blocklist" = lib.mkDefault true;
          })
          (lib.mkIf (config.hardware.asahi.enable or false) {
            disableFeatures = ["WaylandFractionalScaleV1"];
          })
        ];

        assertions = [
          {
            assertion = !(cfg.extraFlags ? "--enable-features");
            message = "Use helium.enableFeatures instead of helium.extraFlags.\"--enable-features\".";
          }
          {
            assertion = !(cfg.extraFlags ? "--disable-features");
            message = "Use helium.disableFeatures instead of helium.extraFlags.\"--disable-features\".";
          }
        ];

        environment.systemPackages = [
          (inputs.wrappers.lib.wrapPackage {
            inherit pkgs;
            package = inputs'.helium.packages.default;
            flagSeparator = "=";
            flags = mergedFlags;
          })
        ];
      };
    }
  );

  flake.modules.darwin.helium = moduleWithSystem ({inputs', ...}: {
    environment.systemPackages = [
      inputs'.helium.packages.default
    ];
  });
}
