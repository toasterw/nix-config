{
  flake.modules.nixos."hosts/homelab" = {
    config,
    pkgs,
    vars,
    ...
  }: let
    backgroundService = {
      AllowedCPUs = vars.ccd1Cpus;
      Nice = 10;
      CPUWeight = 20;
    };

    # Pin only spawned ffmpeg transcode processes to CCD 1 without restricting the main media servers.
    mkCcd1Ffmpeg = ffmpegPkg: let
      wrapped = pkgs.writeShellScript "ffmpeg-ccd1" ''
        exec ${pkgs.util-linux}/bin/taskset -c ${vars.ccd1Cpus} ${pkgs.coreutils}/bin/nice -n 10 ${ffmpegPkg}/bin/ffmpeg "$@"
      '';
    in
      pkgs.symlinkJoin {
        name = "${ffmpegPkg.pname or "ffmpeg"}-ccd1";
        paths = [ffmpegPkg];
        postBuild = ''
          rm "$out/bin/ffmpeg"
          ln -s ${wrapped} "$out/bin/ffmpeg"
        '';
      };

    ccd1NavidromeFfmpeg = mkCcd1Ffmpeg pkgs.ffmpeg-headless;
    ccd1JellyfinFfmpeg = mkCcd1Ffmpeg pkgs.jellyfin-ffmpeg;

    # Swap the --ffmpeg path in Jellyfin's wrapper script without recompiling Jellyfin.
    jellyfinWithCcd1Ffmpeg = pkgs.symlinkJoin {
      name = "jellyfin-${pkgs.jellyfin.version}-ccd1-ffmpeg";
      paths = [pkgs.jellyfin];
      postBuild = ''
        rm "$out/bin/jellyfin"
        substitute "${pkgs.jellyfin}/bin/jellyfin" "$out/bin/jellyfin" \
          --replace-fail "${pkgs.jellyfin-ffmpeg}/bin/ffmpeg" "${ccd1JellyfinFfmpeg}/bin/ffmpeg"
        chmod +x "$out/bin/jellyfin"
      '';
      meta.mainProgram = "jellyfin";
    };
  in {
    sops.secrets."immich/smtp-password".restartUnits = ["immich-server.service"];

    services.jellyfin = {
      package = jellyfinWithCcd1Ffmpeg;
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

    services.navidrome.settings = {
      MusicFolder = "${vars.mediaDir}/music";
      FFmpegPath = "${ccd1NavidromeFfmpeg}/bin/ffmpeg";
    };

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
      jellyfin.unitConfig.RequiresMountsFor = [vars.mediaDir];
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
