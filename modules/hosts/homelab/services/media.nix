{
  flake.modules.nixos."hosts/homelab" = {vars, ...}: {
    services.jellyfin = {
      hardwareAcceleration.type = "qsv";
      transcoding = {
        threadCount = 8;
        throttleTranscoding = true;
        enableIntelLowPowerEncoding = true;
        enableSubtitleExtraction = true;
        encodingPreset = "auto";
        deleteSegments = true;
        h264Crf = 23;
        h265Crf = 28;
        hardwareDecodingCodecs = {
          mpeg2 = true;
          vc1 = true;
          vp8 = true;
        };
      };
    };

    services.navidrome.settings.MusicFolder = "${vars.mediaDir}/music";

    services.immich.mediaLocation = "${vars.immichDir}/library";

    systemd.services = {
      jellyfin = {
        unitConfig.RequiresMountsFor = [vars.mediaDir];
        serviceConfig = {
          AllowedCPUs = vars.ccd1Cpus;
          Nice = 10;
          CPUWeight = 20;
        };
      };
      immich-server.serviceConfig = {
        AllowedCPUs = vars.ccd1Cpus;
        Nice = 10;
        CPUWeight = 20;
      };
      immich-machine-learning.serviceConfig = {
        AllowedCPUs = vars.ccd1Cpus;
        Nice = 10;
        CPUWeight = 20;
      };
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
