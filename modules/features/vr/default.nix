{
  flake.nixosModules.vr = {
    pkgs,
    lib,
    config,
    ...
  }: let
    userHome = config.users.users.${config.user.name}.home;
    steamDir = "${userHome}/.local/share/Steam";
    openvrPaths = pkgs.writeText "openvrpaths.vrpath" (
      builtins.toJSON {
        config = ["${steamDir}/config"];
        external_drivers = null;
        jsonid = "vrpathreg";
        log = ["${steamDir}/logs"];
        runtime = ["${pkgs.xrizer}/lib/xrizer"];
        version = 1;
      }
    );
  in {
    services.monado = {
      enable = true;
      defaultRuntime = true;
      forceDefaultRuntime = true;
    };

    systemd.user.services.monado.environment = {
      STEAMVR_LH_ENABLE = "1";
      XRT_COMPOSITOR_COMPUTE = "0";
      WMR_HANDTRACKING = "0";
    };

    environment.systemPackages = [
      pkgs.xrizer
      pkgs.wayvr
    ];

    systemd.user.tmpfiles.users.${config.user.name}.rules = [
      "d %h/.config/openvr 0755 - - -"
      "L+ %h/.config/openvr/openvrpaths.vrpath - - - - ${openvrPaths}"
    ];

    programs.steam.package = lib.mkIf config.programs.steam.enable (
      lib.mkDefault (
        pkgs.steam.override {
          extraProfile = ''
            export PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES=1
            unset TZ
          '';
        }
      )
    );
  };
}
