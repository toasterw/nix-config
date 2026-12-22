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
      openFirewall = lib.mkDefault false;
      settings = {
        Address = lib.mkDefault "127.0.0.1";
        Port = lib.mkDefault 4533;
        EnableInsightsCollector = lib.mkDefault false;
      };
    };

    systemd.services.navidrome.unitConfig.RequiresMountsFor =
      lib.mkIf (config.services.navidrome.settings ? MusicFolder) [
        config.services.navidrome.settings.MusicFolder
      ];
  };
}
