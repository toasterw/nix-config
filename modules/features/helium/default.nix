{inputs, ...}: {
  flake.nixosModules.helium = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.helium;
    baseFlags = removeAttrs cfg.extraFlags [
      "--enable-features"
      "--disable-features"
    ];
    enabledFeatures =
      cfg.enableFeatures
      ++ lib.optional (cfg.extraFlags ? "--enable-features") cfg.extraFlags."--enable-features";
    disabledFeatures =
      cfg.disableFeatures
      ++ lib.optional (cfg.extraFlags ? "--disable-features") cfg.extraFlags."--disable-features";
    mergedFlags =
      baseFlags
      // lib.optionalAttrs (enabledFeatures != []) {
        "--enable-features" = lib.concatStringsSep "," (lib.unique enabledFeatures);
      }
      // lib.optionalAttrs (disabledFeatures != []) {
        "--disable-features" = lib.concatStringsSep "," (lib.unique disabledFeatures);
      };
  in {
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
      helium = lib.mkIf (lib.elem "nvidia" config.services.xserver.videoDrivers) {
        enableFeatures = [
          "WaylandWindowDecorations"
          "VaapiOnNvidiaGPUs"
          "VaapiIgnoreDriverChecks"
          "AcceleratedVideoDecodeLinuxGL"
          "AcceleratedVideoDecodeLinuxZeroCopyGL"
        ];
        extraFlags."--ignore-gpu-blocklist" = true;
      };

      environment.systemPackages = [
        (inputs.wrappers.lib.wrapPackage {
          inherit pkgs;
          package = inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default;
          flagSeparator = "=";
          flags = mergedFlags;
        })
      ];
    };
  };
}
