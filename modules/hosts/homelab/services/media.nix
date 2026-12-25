{
  flake.modules.nixos."hosts/homelab" = {vars, ...}: let
    backgroundService = {
      AllowedCPUs = vars.ccd1Cpus;
      Nice = 10;
      CPUWeight = 20;
    };
  in {
    services.jellyfin = {
      hardwareAcceleration.type = "qsv";
      transcoding = {
        threadCount = 8;
        throttleTranscoding = true;
        enableIntelLowPowerEncoding = true;
        hardwareDecodingCodecs = {
          mpeg2 = true;
          vc1 = false;
          vp8 = true;
        };
      };
    };

    services.navidrome.settings.MusicFolder = "${vars.mediaDir}/music";

    services.immich.mediaLocation = "${vars.immichDir}/library";

    systemd.services = {
      jellyfin = {
        unitConfig.RequiresMountsFor = [vars.mediaDir];
        serviceConfig = backgroundService;
      };
      navidrome.unitConfig.ConditionPathIsMountPoint = vars.mediaDir;
      immich-server.serviceConfig = backgroundService;
      immich-machine-learning.serviceConfig = backgroundService;
    };

    firewall.isolatedServices = {
      seerr = [];
      jellyfin = [];
      navidrome = [];
      immich-server = [];
      immich-machine-learning = [];
    };
  };
}
