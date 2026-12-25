{inputs, ...}: {
  flake.modules.nixos.immich = {
    lib,
    pkgs,
    config,
    modulesPath,
    ...
  }: let
    hwAccel = config.hardware.graphics.enable;
    useUnstableModule = toString modulesPath != "${inputs.nixpkgs}/nixos/modules";
  in {
    disabledModules = lib.optional useUnstableModule "services/web-apps/immich.nix";
    imports = lib.optional useUnstableModule "${inputs.nixpkgs}/nixos/modules/services/web-apps/immich.nix";

    services.immich = {
      enable = true;
      package = lib.mkDefault inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.immich;
      host = lib.mkDefault "127.0.0.1";
      mediaLocation = lib.mkDefault "/mnt/immich";
      accelerationDevices = lib.mkDefault (
        if hwAccel
        then ["/dev/dri/renderD128"]
        else []
      );
    };

    # Pin a static UID so ZFS dataset ownership stays stable across rebuilds/reinstalls.
    users.users.immich = {
      uid = lib.mkDefault 826;
      extraGroups = lib.optionals hwAccel ["render" "video"];
    };

    users.groups.immich = {
      gid = lib.mkDefault 826;
    };

    systemd.services.immich-server = {
      unitConfig.RequiresMountsFor = [config.services.immich.mediaLocation];
    };
  };
}
