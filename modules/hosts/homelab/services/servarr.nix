{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    vars,
    ...
  }: let
    hasSecret = name: config.sops.secrets ? ${name};
    secretAttr = name: lib.optionalAttrs (hasSecret name) {_secret = config.sops.secrets.${name}.path;};
  in {
    sops.secrets = {
      "bazarr/api-key".restartUnits = ["bazarr.service"];
      "bazarr/flask-secret".restartUnits = ["bazarr.service"];
      "prowlarr/env".restartUnits = ["prowlarr.service"];
      "radarr/api-key".restartUnits = ["bazarr.service"];
      "radarr/env".restartUnits = ["radarr.service"];
      "sonarr/api-key".restartUnits = ["bazarr.service"];
      "sonarr/env".restartUnits = ["sonarr.service"];
    };

    services.sonarr = {
      settings = {
        app.instancename = "Sonarr";
        server = {
          bindaddress = "127.0.0.1";
          port = 8989;
        };
        auth = {
          method = "External";
          required = "Enabled";
        };
        log = {
          level = "info";
          analyticsEnabled = false;
        };
      };
      environmentFiles = [config.sops.secrets."sonarr/env".path];
    };

    services.radarr = {
      settings = {
        app.instancename = "Radarr";
        server = {
          bindaddress = "127.0.0.1";
          port = 7878;
        };
        auth = {
          method = "External";
          required = "Enabled";
        };
        log = {
          level = "info";
          analyticsEnabled = false;
        };
      };
      environmentFiles = [config.sops.secrets."radarr/env".path];
    };

    services.prowlarr = {
      settings = {
        app.instancename = "Prowlarr";
        server = {
          bindaddress = "127.0.0.1";
          port = 9696;
        };
        auth = {
          method = "External";
          required = "Enabled";
        };
        log = {
          level = "info";
          analyticsEnabled = false;
        };
      };
      environmentFiles = [config.sops.secrets."prowlarr/env".path];
    };

    services.bazarr.settings = {
      analytics.enabled = false;
      auth = {
        allow_iframe_embedding = false;
        type = null;
        apikey._secret = config.sops.secrets."bazarr/api-key".path;
      };
      backup = {
        day = 6;
        frequency = "Weekly";
        hour = 3;
        retention = 31;
      };
      embeddedsubtitles = {
        fallback_lang = "en";
        hi_fallback = false;
        prefer_embedded = false;
        timeout = 600;
        unknown_as_fallback = false;
        use_mediainfo = false;
      };
      general = {
        adaptive_searching = true;
        adaptive_searching_delay = "3w";
        adaptive_searching_delta = "1w";
        base_url = "";
        chmod = "0640";
        chmod_enabled = false;
        concurrent_jobs = 4;
        days_to_upgrade_subs = 30;
        debug = false;
        embedded_subs_show_desired = true;
        embedded_subtitles_parser = "ffprobe";
        enabled_providers = [
          "opensubtitlescom"
          "betaseries"
          "subvault"
          "subdl"
          "supersubtitles"
          "tvsubtitles"
          "yifysubtitles"
        ];
        flask_secret_key._secret = config.sops.secrets."bazarr/flask-secret".path;
        hi_extension = "hi";
        instance_name = "Bazarr";
        ip = "127.0.0.1";
        minimum_score = 90;
        minimum_score_movie = 80;
        movie_default_enabled = true;
        movie_default_profile = 1;
        multithreading = true;
        page_size = 25;
        port = 6767;
        serie_default_enabled = true;
        serie_default_profile = 1;
        show_live_badge = true;
        subfolder = "current";
        theme = "auto";
        upgrade_frequency = 12;
        upgrade_manual = true;
        upgrade_subs = true;
        use_embedded_subs = true;
        use_radarr = true;
        use_scenename = true;
        use_sonarr = true;
        utf8_encode = true;
        wanted_search_frequency = 6;
        wanted_search_frequency_movie = 6;
      };
      opensubtitlescom =
        {
          username = "toasterw";
          use_hash = true;
          include_ai_translated = false;
          include_machine_translated = false;
        }
        // lib.optionalAttrs (hasSecret "bazarr/opensubtitles-password") {
          password = secretAttr "bazarr/opensubtitles-password";
        };
      betaseries = lib.optionalAttrs (hasSecret "bazarr/betaseries-token") {
        token = secretAttr "bazarr/betaseries-token";
      };
      subdl =
        {
          ai_translate = false;
          include_ai_translated = false;
        }
        // lib.optionalAttrs (hasSecret "bazarr/subdl-api-key") {
          api_key = secretAttr "bazarr/subdl-api-key";
        };
      radarr = {
        apikey._secret = config.sops.secrets."radarr/api-key".path;
        ip = "127.0.0.1";
        port = 7878;
        ssl = false;
        base_url = "";
        full_update = "Daily";
        full_update_day = 6;
        full_update_hour = 4;
        http_timeout = 60;
        movies_sync = 60;
        movies_sync_on_live = true;
        only_monitored = false;
        use_ffprobe_cache = true;
      };
      sonarr = {
        apikey._secret = config.sops.secrets."sonarr/api-key".path;
        ip = "127.0.0.1";
        port = 8989;
        ssl = false;
        base_url = "";
        full_update = "Daily";
        full_update_day = 6;
        full_update_hour = 4;
        http_timeout = 60;
        series_sync = 60;
        series_sync_on_live = true;
        only_monitored = false;
        use_ffprobe_cache = true;
      };
      subsync = {
        concurrent_syncs = 1;
        engine = "ffsubsync";
        gss = true;
        max_offset_seconds = 60;
        no_fix_framerate = true;
        quality_max_framerate_deviation = 0.1;
        quality_max_offset_seconds = 30;
        subsync_movie_threshold = 86;
        subsync_threshold = 96;
        use_subsync = true;
        use_subsync_movie_threshold = true;
        use_subsync_threshold = true;
      };
    };

    services.recyclarr.configuration = {
      radarr.main = {
        base_url = "http://127.0.0.1:7878";
        api_key._secret = config.sops.secrets."radarr/api-key".path;
        delete_old_custom_formats = true;
        media_naming = {
          folder = "jellyfin-imdb";
          movie = {
            rename = true;
            standard = "jellyfin-imdb";
          };
        };
        quality_profiles = [
          {
            trash_id = "d1d310673359205736b4b84acd5ea8c8";
            name = "Remux 2160p (Combined)";
            reset_unmatched_scores.enabled = true;
          }
          {
            trash_id = "d1d310673359205736b4b84acd5ea8c8";
            name = "Bluray 2160p (Combined)";
            reset_unmatched_scores.enabled = true;
            upgrade = {
              allowed = true;
              until_quality = "Bluray-2160p";
              until_score = 10000;
            };
            qualities = [
              {name = "Bluray-2160p";}
              {
                name = "WEB 2160p";
                qualities = [
                  "WEBDL-2160p"
                  "WEBRip-2160p"
                ];
              }
              {name = "Remux-1080p";}
              {name = "Bluray-1080p";}
              {
                name = "WEB 1080p";
                qualities = [
                  "WEBDL-1080p"
                  "WEBRip-1080p"
                ];
              }
            ];
          }
          {
            trash_id = "722b624f9af1e492284c4bc842153a38";
            name = "[Anime] Remux-2160p (Combined)";
            reset_unmatched_scores.enabled = true;
            min_format_score = 100;
            upgrade = {
              allowed = true;
              until_quality = "Remux 1080p";
              until_score = 10000;
            };
            qualities = [
              {
                name = "Remux-2160p | Bluray-2160p";
                qualities = [
                  "Remux-2160p"
                  "Bluray-2160p"
                ];
              }
              {
                name = "Remux 1080p";
                qualities = [
                  "Remux-1080p"
                  "Bluray-1080p"
                ];
              }
              {
                name = "WEB 1080p";
                qualities = [
                  "WEBDL-1080p"
                  "WEBRip-1080p"
                  "HDTV-1080p"
                ];
              }
              {name = "Bluray-720p";}
              {
                name = "WEB 720p";
                qualities = [
                  "WEBDL-720p"
                  "WEBRip-720p"
                  "HDTV-720p"
                ];
              }
              {name = "Bluray-576p";}
              {name = "Bluray-480p";}
              {
                name = "WEB 480p";
                qualities = [
                  "WEBDL-480p"
                  "WEBRip-480p"
                ];
              }
              {name = "DVD";}
              {name = "SDTV";}
            ];
          }
        ];
        custom_format_groups.add = [
          {
            # [HDR Formats] DV (w/o HDR fallback) (-10000)
            trash_id = "7fc2751eef7e6bdc70b74136e5e35c76";
            assign_scores_to = [
              {name = "Remux 2160p (Combined)";}
              {name = "Bluray 2160p (Combined)";}
            ];
          }
          {
            # [HDR Formats] HDR10+ Boost (+100)
            trash_id = "b29413a7487478fe98228ce79e5689e4";
            assign_scores_to = [
              {name = "Remux 2160p (Combined)";}
              {name = "Bluray 2160p (Combined)";}
            ];
          }
        ];
        custom_formats = [
          {
            trash_ids = [
              "a5d148168c4506b55cf53984107c396e" # 10bit
              "4a3b087eea2ce012fcc1ce319259a3be" # Anime Dual Audio
              "064af5f084a0a24458cc8ecd3220f93f" # Uncensored
            ];
            assign_scores_to = [
              {
                name = "[Anime] Remux-2160p (Combined)";
                score = 1;
              }
            ];
          }
        ];
      };
      sonarr.main = {
        base_url = "http://127.0.0.1:8989";
        api_key._secret = config.sops.secrets."sonarr/api-key".path;
        delete_old_custom_formats = true;
        media_naming = {
          series = "jellyfin-tvdb";
          season = "default";
          episodes = {
            rename = true;
            standard = "default";
            daily = "default";
            anime = "default";
          };
        };
        quality_profiles = [
          {
            trash_id = "361717d531db5a6002e0f547ace46551";
            name = "Remux 2160p";
            reset_unmatched_scores.enabled = true;
          }
          {
            trash_id = "361717d531db5a6002e0f547ace46551";
            name = "Bluray 2160p";
            reset_unmatched_scores.enabled = true;
            upgrade = {
              allowed = true;
              until_quality = "Bluray-2160p";
              until_score = 10000;
            };
            qualities = [
              {name = "Bluray-2160p";}
              {
                name = "WEB 2160p";
                qualities = [
                  "WEBDL-2160p"
                  "WEBRip-2160p"
                ];
              }
              {name = "Bluray-1080p Remux";}
              {
                name = "WEB 1080p";
                qualities = [
                  "WEBDL-1080p"
                  "WEBRip-1080p"
                ];
              }
              {name = "Bluray-1080p";}
              {name = "HDTV-1080p";}
              {
                name = "WEB 720p";
                qualities = [
                  "WEBDL-720p"
                  "WEBRip-720p"
                ];
              }
              {name = "Bluray-720p";}
              {name = "HDTV-720p";}
            ];
          }
          {
            trash_id = "20e0fc959f1f1704bed501f23bdae76f";
            name = "[Anime] Remux-1080p";
            reset_unmatched_scores.enabled = true;
          }
        ];
        custom_format_groups.add = [
          {
            # [HDR Formats] HDR10+ Boost (+100)
            trash_id = "7d366c213e5c23a052b157356fac1921";
            assign_scores_to = [
              {name = "Remux 2160p";}
              {name = "Bluray 2160p";}
            ];
          }
        ];
        custom_formats = [
          {
            trash_ids = [
              "b2550eb333d27b75833e25b8c2557b38" # 10bit
              "418f50b10f1907201b6cfdf881f467b7" # Anime Dual Audio
              "026d5aadd1a6b4e550b134cb6c72b3ca" # Uncensored
            ];
            assign_scores_to = [
              {
                name = "[Anime] Remux-1080p";
                score = 1;
              }
            ];
          }
        ];
      };
    };

    systemd.services = lib.genAttrs ["sonarr" "radarr" "bazarr"] (_: {
      unitConfig.RequiresMountsFor = [vars.mediaDir];
    });

    firewall.isolatedServices = {
      flaresolverr = [];
      sonarr = ["10.200.0.2/32"];
      radarr = ["10.200.0.2/32"];
      prowlarr = ["10.200.0.2/32"];
      bazarr = [];
    };
  };
}
