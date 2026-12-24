let
  vars = import ../_vars.nix;
in {
  flake.modules.nixos."hosts/homelab" = {
    services.jellyfin = {
      hardwareAcceleration = {
        enable = true;
        type = "qsv";
        device = "/dev/dri/renderD128";
      };
      transcoding = {
        threadCount = 8;
        throttleTranscoding = true;
        enableToneMapping = true;
        enableHardwareEncoding = true;
        enableIntelLowPowerEncoding = true;
        enableSubtitleExtraction = true;
        encodingPreset = "auto";
        deleteSegments = true;
        h264Crf = 23;
        h265Crf = 28;
        hardwareDecodingCodecs = {
          h264 = true;
          hevc = true;
          hevc10bit = true;
          mpeg2 = true;
          vc1 = true;
          vp8 = true;
          vp9 = true;
          av1 = true;
        };
        hardwareEncodingCodecs = {
          hevc = true;
          av1 = true;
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
  };
}
