{inputs, ...}: {
  flake.modules.nixos.pterodactyl-panel = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.pterodactyl-panel;
    panelPkg = pkgs.callPackage ./_package.nix {
      src = inputs.pterodactyl-panel-src;
    };
    inherit (cfg.package.passthru) php;
    appDir = "${cfg.package}/share/php/pterodactyl-panel";
    state = cfg.dataDir;
    secretsEnv = "/run/pterodactyl/secrets.env";

    redisCfg = config.services.redis.servers.pterodactyl;

    env =
      {
        APP_ENV = "production";
        APP_DEBUG = "false";
        APP_URL = cfg.appUrl;

        DB_CONNECTION = "mysql";
        DB_DATABASE = cfg.database.name;
        DB_USERNAME = cfg.database.user;
        DB_HOST = "";
        DB_SOCKET = "/run/mysqld/mysqld.sock";

        REDIS_SCHEME = "unix";
        REDIS_PATH = redisCfg.unixSocket;
        CACHE_DRIVER = "redis";
        CACHE_STORE = "redis";
        SESSION_DRIVER = "redis";
        QUEUE_CONNECTION = "redis";

        LARAVEL_STORAGE_PATH = "${state}/storage";
        APP_SERVICES_CACHE = "${state}/cache/services.php";
        APP_PACKAGES_CACHE = "${state}/cache/packages.php";
        APP_CONFIG_CACHE = "${state}/cache/config.php";
        APP_ROUTES_CACHE = "${state}/cache/routes.php";
        APP_EVENTS_CACHE = "${state}/cache/events.php";
        VIEW_COMPILED_PATH = "${state}/storage/framework/views";
      }
      // cfg.extraEnvironment;

    appServiceConfig = {
      User = cfg.user;
      Group = cfg.group;
      EnvironmentFile = secretsEnv;
      WorkingDirectory = appDir;
    };

    panelWritePaths = [
      "${state}/storage"
      "${state}/cache"
    ];

    hardenedServiceConfig = {
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectKernelLogs = true;
      ProtectControlGroups = true;
      ProtectClock = true;
      ProtectHostname = true;
      ProtectProc = "invisible";
      ProcSubset = "pid";
      LockPersonality = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      RestrictNamespaces = true;
      RemoveIPC = true;
      CapabilityBoundingSet = "";
      SystemCallArchitectures = "native";
      SystemCallFilter = ["@system-service" "~@privileged" "~@resources"];
      RestrictAddressFamilies = ["AF_UNIX" "AF_INET" "AF_INET6"];
      ReadWritePaths = panelWritePaths;
      UMask = "0027";
    };

    appUnitDeps = ["pterodactyl-env.service"];

    artisan = pkgs.writeShellScriptBin "pterodactyl-artisan" ''
      set -euo pipefail
      if [ "$(id -u)" -ne 0 ]; then
        echo "pterodactyl-artisan must be run as root (it reads the secret files)" >&2
        exit 1
      fi
      cd ${appDir}
      export PATH=${lib.makeBinPath [pkgs.mariadb]}:$PATH
      export APP_KEY="$(tr -d '\r\n' < ${lib.escapeShellArg (toString cfg.appKeyFile)})"
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList
        (n: v: "export ${n}=${lib.escapeShellArg v}")
        env)}
      ${lib.optionalString (cfg.extraEnvironmentFile != null) ''
        while IFS= read -r line || [ -n "$line" ]; do
          case "$line" in
            ""|\#*) continue ;;
          esac
          key="''${line%%=*}"
          val="''${line#*=}"
          case "$val" in
            \"*\") val="''${val#\"}"; val="''${val%\"}" ;;
            \'*\') val="''${val#\'}"; val="''${val%\'}" ;;
          esac
          export "$key=$val"
        done < ${lib.escapeShellArg (toString cfg.extraEnvironmentFile)}
      ''}
      exec ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg cfg.user} --preserve-environment -- \
        ${php}/bin/php artisan "$@"
    '';
  in {
    key = "flake.modules.nixos.pterodactyl-panel";

    options.pterodactyl-panel = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.appKeyFile != null;
        defaultText = lib.literalExpression "config.pterodactyl-panel.appKeyFile != null";
        description = "Whether to enable Pterodactyl Panel (defaults to true when appKeyFile is set).";
      };

      package = lib.mkOption {
        type = lib.types.package;
        default = panelPkg;
        defaultText = lib.literalExpression "pkgs.callPackage ./_package.nix { src = inputs.pterodactyl-panel-src; }";
        description = "The Pterodactyl Panel package (must expose `passthru.php`).";
      };

      user = lib.mkOption {
        type = lib.types.str;
        default = "pterodactyl";
        description = "System user under which Pterodactyl Panel runs.";
      };

      group = lib.mkOption {
        type = lib.types.str;
        default = "pterodactyl";
        description = "System group under which Pterodactyl Panel runs.";
      };

      dataDir = lib.mkOption {
        type = lib.types.path;
        default = "/var/lib/pterodactyl";
        description = "Mutable state directory for storage, logs, and compiled caches.";
      };

      listenAddress = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Local address Nginx binds to for the Panel PHP-FPM bridge.";
      };

      listenPort = lib.mkOption {
        type = lib.types.port;
        default = 8081;
        description = "Local TCP port Nginx binds to for the Panel PHP-FPM bridge.";
      };

      appUrl = lib.mkOption {
        type = lib.types.str;
        default = "http://${cfg.listenAddress}:${toString cfg.listenPort}";
        defaultText = lib.literalExpression ''"http://''${config.pterodactyl-panel.listenAddress}:''${toString config.pterodactyl-panel.listenPort}"'';
        description = "Public APP_URL used by Laravel for generated links and node auto-deploy commands.";
      };

      appKeyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.externalPath;
        default = null;
        description = "File containing APP_KEY (including the `base64:` prefix).";
      };

      database = {
        name = lib.mkOption {
          type = lib.types.str;
          default = "panel";
          description = "Local MariaDB database name.";
        };

        user = lib.mkOption {
          type = lib.types.str;
          default = "pterodactyl";
          description = "Local MariaDB database username (authenticated via Unix socket).";
        };
      };

      extraEnvironment = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {};
        example = {
          MAIL_MAILER = "smtp";
          MAIL_HOST = "smtp.example.com";
        };
        description = "Extra non-secret environment variables passed to Pterodactyl Panel.";
      };

      extraEnvironmentFile = lib.mkOption {
        type = lib.types.nullOr lib.types.externalPath;
        default = null;
        description = "Optional environment file containing additional secret variables (e.g. S3/R2 backup credentials, SMTP passwords) appended to Pterodactyl's runtime environment.";
      };
    };

    config = lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = cfg.appKeyFile != null;
          message = "pterodactyl-panel.appKeyFile must be set when pterodactyl-panel is enabled.";
        }
      ];

      users.users.${cfg.user} = {
        isSystemUser = true;
        inherit (cfg) group;
        extraGroups = [redisCfg.group];
        home = cfg.dataDir;
      };
      users.groups.${cfg.group} = {};

      environment.systemPackages = [artisan];

      systemd.tmpfiles.rules =
        map (d: "d ${d} 0750 ${cfg.user} ${cfg.group} - -") [
          state
          "${state}/cache"
          "${state}/storage"
          "${state}/storage/app"
          "${state}/storage/app/public"
          "${state}/storage/framework"
          "${state}/storage/framework/cache"
          "${state}/storage/framework/sessions"
          "${state}/storage/framework/views"
          "${state}/storage/logs"
        ];

      services.redis.servers.pterodactyl = {
        enable = true;
        port = 0;
        unixSocketPerm = 660;
      };

      services.mysql = {
        enable = true;
        package = lib.mkDefault pkgs.mariadb;
        settings.mysqld.skip-networking = lib.mkDefault true;
        ensureDatabases = [cfg.database.name];
        ensureUsers = [
          {
            name = cfg.database.user;
            ensurePermissions."${cfg.database.name}.*" = "ALL PRIVILEGES";
          }
        ];
      };

      services.mysqlBackup.databases = [cfg.database.name];

      systemd.services.pterodactyl-env = {
        description = "Pterodactyl runtime secrets";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          RuntimeDirectory = "pterodactyl";
          RuntimeDirectoryPreserve = true;
          RuntimeDirectoryMode = "0700";
        };
        script = ''
          set -euo pipefail
          umask 077
          tmp="${secretsEnv}.tmp"
          {
            printf 'APP_KEY=%s\n' "$(tr -d '\r\n' < ${lib.escapeShellArg (toString cfg.appKeyFile)})"
            ${lib.optionalString (cfg.extraEnvironmentFile != null) ''
            cat ${lib.escapeShellArg (toString cfg.extraEnvironmentFile)}
            printf '\n'
          ''}
          } > "$tmp"
          mv -f "$tmp" ${secretsEnv}
        '';
      };

      systemd.services.pterodactyl-migrate = {
        description = "Pterodactyl database migrations";
        wantedBy = ["multi-user.target"];
        requires = appUnitDeps;
        after = appUnitDeps ++ ["redis-pterodactyl.service" "mysql.service"];
        wants = ["redis-pterodactyl.service"];
        path = [pkgs.mariadb];
        environment = env;
        restartTriggers = [cfg.package];
        serviceConfig =
          appServiceConfig
          // hardenedServiceConfig
          // {
            Type = "oneshot";
            RemainAfterExit = true;
          };
        script = ''
          set -euo pipefail
          rm -f ${lib.escapeShellArg state}/cache/*.php ${lib.escapeShellArg state}/storage/framework/views/*.php
          ${php}/bin/php artisan config:clear
          ${php}/bin/php artisan view:clear
          ${php}/bin/php artisan migrate --seed --force
        '';
      };

      services.phpfpm.pools.pterodactyl = {
        inherit (cfg) user;
        inherit (cfg) group;
        phpPackage = php;
        settings = {
          "listen.owner" = config.services.nginx.user;
          "listen.group" = config.services.nginx.group;
          "pm" = "dynamic";
          "pm.max_children" = 32;
          "pm.start_servers" = 2;
          "pm.min_spare_servers" = 2;
          "pm.max_spare_servers" = 4;
          "clear_env" = "no";
          "catch_workers_output" = "yes";
        };
      };

      systemd.services.phpfpm-pterodactyl = {
        requires = appUnitDeps ++ ["pterodactyl-migrate.service"];
        after = appUnitDeps ++ ["pterodactyl-migrate.service"];
        environment = env;
        restartTriggers = [cfg.package];
        serviceConfig = {
          EnvironmentFile = secretsEnv;
          # Upstream phpfpm already sets full systemd sandboxing plus the capabilities
          # (CAP_CHOWN/CAP_SETUID/CAP_SETGID) needed to chown the nginx socket and drop to cfg.user.
          ProtectSystem = lib.mkForce "strict";
          RestrictAddressFamilies = lib.mkForce ["AF_UNIX" "AF_INET" "AF_INET6"];
          ReadWritePaths = panelWritePaths;
        };
      };

      # Local-only Nginx bridge for PHP-FPM; Pangolin/Traefik terminates TLS on :80/:443.
      services.nginx = {
        enable = true;
        virtualHosts."pterodactyl-panel" = {
          listen = [
            {
              addr = cfg.listenAddress;
              port = cfg.listenPort;
            }
          ];
          serverName = "_";
          root = "${appDir}/public";
          extraConfig = ''
            index index.php;
            client_max_body_size 100m;
          '';
          locations."/".extraConfig = ''
            try_files $uri $uri/ /index.php?$query_string;
          '';
          locations."~ \\.php$".extraConfig = ''
            fastcgi_split_path_info ^(.+\.php)(/.+)$;
            fastcgi_pass unix:${config.services.phpfpm.pools.pterodactyl.socket};
            include ${config.services.nginx.package}/conf/fastcgi.conf;
            fastcgi_read_timeout 300;
            fastcgi_buffer_size 16k;
            fastcgi_buffers 4 16k;
          '';
          locations."~ /\\.ht".extraConfig = "deny all;";
        };
      };

      systemd.services.pteroq = {
        description = "Pterodactyl Queue Worker";
        wantedBy = ["multi-user.target"];
        requires = appUnitDeps ++ ["pterodactyl-migrate.service"];
        after =
          appUnitDeps
          ++ [
            "pterodactyl-migrate.service"
            "redis-pterodactyl.service"
          ];
        environment = env;
        restartTriggers = [cfg.package];
        startLimitIntervalSec = 180;
        startLimitBurst = 30;
        serviceConfig =
          appServiceConfig
          // hardenedServiceConfig
          // {
            ExecStart = "${php}/bin/php artisan queue:work --queue=high,standard,low --sleep=3 --tries=3";
            Restart = "always";
            RestartSec = "5s";
          };
      };

      systemd.services.pterodactyl-scheduler = {
        description = "Pterodactyl scheduler tick";
        requires = appUnitDeps;
        after = appUnitDeps ++ ["pterodactyl-migrate.service"];
        environment = env;
        serviceConfig =
          appServiceConfig
          // hardenedServiceConfig
          // {
            Type = "oneshot";
            ExecStart = "${php}/bin/php artisan schedule:run";
          };
      };

      systemd.timers.pterodactyl-scheduler = {
        wantedBy = ["timers.target"];
        timerConfig = {
          OnCalendar = "minutely";
          AccuracySec = "1s";
        };
      };
    };
  };
}
