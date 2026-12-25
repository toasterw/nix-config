{
  flake.modules.nixos.navidrome = {
    lib,
    config,
    ...
  }: {
    users.groups.media = lib.mkDefault {};

    services.navidrome = {
      enable = true;
      group = lib.mkDefault "media";
    };

    # Suppress upstream tmpfiles `d` rule for MusicFolder so systemd-tmpfiles-setup never
    # creates a shadow rootfs directory or 0700 folder before a nofail NAS mount comes up.
    systemd.tmpfiles.settings.navidromeDirs = lib.mkForce {};

    systemd.services.navidrome.unitConfig.RequiresMountsFor =
      lib.mkIf (config.services.navidrome.settings ? MusicFolder) [
        config.services.navidrome.settings.MusicFolder
      ];
  };
}
