{
  flake.modules.nixos.vr = {
    pkgs,
    lib,
    config,
    ...
  }: let
    normalUsers = lib.filterAttrs (_: u: u.isNormalUser) config.users.users;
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

    systemd.user.tmpfiles.users =
      lib.mapAttrs (name: u: let
        steamDir = "${u.home}/.local/share/Steam";
        openvrPaths = pkgs.writeText "openvrpaths-${name}.vrpath" (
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
        rules = [
          "d %h/.config/openvr 0755 - - -"
          "L+ %h/.config/openvr/openvrpaths.vrpath - - - - ${openvrPaths}"
        ];
      })
      normalUsers;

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
