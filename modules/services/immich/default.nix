{
  flake.modules.nixos.immich = {
    lib,
    config,
    ...
  }: let
    hwAccel = config.hardware.graphics.enable;
  in {
    users.groups.media = lib.mkDefault {};

    services.immich = {
      enable = true;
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
