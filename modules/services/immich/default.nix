{inputs, ...}: {
  flake.modules.nixos.immich = {
    lib,
    pkgs,
    config,
    ...
  }: let
    hwAccel = config.hardware.graphics.enable;
    immichPkgs = import inputs.nixpkgs-immich {
      inherit (pkgs.stdenv.hostPlatform) system;
      config.allowUnfree = true;
    };
  in {
    disabledModules = ["services/web-apps/immich.nix"];
    imports = ["${inputs.nixpkgs-immich}/nixos/modules/services/web-apps/immich.nix"];

    services.immich = {
      enable = true;
      package = lib.mkDefault immichPkgs.immich;
      host = lib.mkDefault "127.0.0.1";
      port = lib.mkDefault 2283;
      openFirewall = lib.mkDefault false;
      mediaLocation = lib.mkDefault "/mnt/immich";
      group = lib.mkDefault "immich";
      accelerationDevices = lib.mkDefault (
        if hwAccel
        then ["/dev/dri/renderD128"]
        else []
      );
    };

    # Pin a static UID so ZFS dataset ownership stays stable across rebuilds/reinstalls.
    users.users.immich = {
      uid = lib.mkDefault 988;
      extraGroups = lib.optionals hwAccel ["render" "video"];
    };

    users.groups.immich = {
      gid = lib.mkDefault 988;
    };

    systemd.services.immich-server = {
      unitConfig.RequiresMountsFor = [config.services.immich.mediaLocation];
    };
  };
}
