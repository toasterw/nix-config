{
  flake.modules.nixos."hosts/homelab" = {
    config,
    vars,
    ...
  }: let
    backgroundService = {
      AllowedCPUs = vars.ccd1Cpus;
      Nice = 10;
      CPUWeight = 20;
    };
  in {
    sops.secrets."immich/smtp-password".restartUnits = ["immich-server.service"];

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

    services.immich = {
      mediaLocation = "${vars.immichDir}/library";
      settings.notifications.smtp = {
        enabled = true;
        from = "Immich Photo Server <no-reply@${vars.domain}>";
        replyTo = "";
        transport = {
          host = "smtp.protonmail.ch";
          port = 587;
          secure = false;
          ignoreCert = false;
          username = "no-reply@${vars.domain}";
          password._secret = config.sops.secrets."immich/smtp-password".path;
        };
      };
    };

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
