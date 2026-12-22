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

    users.groups.media = lib.mkDefault {};

    services.immich = {
      enable = true;
      package = lib.mkDefault immichPkgs.immich;
      host = lib.mkDefault "127.0.0.1";
      port = lib.mkDefault 2283;
      openFirewall = lib.mkDefault false;
      mediaLocation = lib.mkDefault "/mnt/immich";
      group = lib.mkDefault "media";
      accelerationDevices = lib.mkDefault (
        if hwAccel
        then null
        else []
      );
    };

    # Pin a static UID so ZFS dataset ownership stays stable across rebuilds/reinstalls.
    users.users.immich = {
      uid = lib.mkDefault 988;
      extraGroups = lib.optionals hwAccel ["render" "video"];
    };

    systemd.services.immich-server = {
      unitConfig.RequiresMountsFor = [config.services.immich.mediaLocation];
      serviceConfig.UMask = lib.mkForce "0007";
    };

    # Neutralize upstream's `e <mediaLocation> 0700 immich immich` tmpfiles rule,
    # which strips shared media group permissions on the ZFS dataset.
    systemd.tmpfiles.settings.immich = lib.mkForce {};
  };
}
