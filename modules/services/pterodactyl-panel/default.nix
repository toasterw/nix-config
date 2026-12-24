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
    php = cfg.package.passthru.php;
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
      // (
        if cfg.database.createLocally
        then {
          DB_HOST = "";
          DB_SOCKET = "/run/mysqld/mysqld.sock";
        }
        else {
          DB_HOST = cfg.database.host;
          DB_PORT = toString cfg.database.port;
        }
      )
      // cfg.extraEnvironment;

    appServiceConfig = {
      User = cfg.user;
      Group = cfg.group;
      EnvironmentFile = secretsEnv;
      WorkingDirectory = appDir;
    };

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
      ReadWritePaths = [state];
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
      ${lib.optionalString (!cfg.database.createLocally && cfg.database.passwordFile != null) ''
        export DB_PASSWORD="$(tr -d '\r\n' < ${lib.escapeShellArg (toString cfg.database.passwordFile)})"
      ''}
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList
        (n: v: "export ${n}=${lib.escapeShellArg v}")
        env)}
      ${lib.optionalString (cfg.extraEnvironmentFile != null) ''
        set -a
        source ${lib.escapeShellArg (toString cfg.extraEnvironmentFile)}
        set +a
      ''}
      exec ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg cfg.user} --preserve-environment -- \
        ${php}/bin/php artisan "$@"
    '';
  in {
    key = "flake.modules.nixos.pterodactyl-panel";

    options.pterodactyl-panel = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.appKeyFile != null && (cfg.database.createLocally || cfg.database.passwordFile != null);
        defaultText = lib.literalExpression "config.pterodactyl-panel.appKeyFile != null && (config.pterodactyl-panel.database.createLocally || config.pterodactyl-panel.database.passwordFile != null)";
        description = "Whether to enable Pterodactyl Panel (defaults to true when appKeyFile is set and database auth is configured).";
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
        createLocally = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to provision a local MariaDB database and user.";
        };

        host = lib.mkOption {
          type = lib.types.str;
          default = "127.0.0.1";
          description = "Database hostname.";
        };

        port = lib.mkOption {
          type = lib.types.port;
          default = 3306;
          description = "Database TCP port.";
        };

        name = lib.mkOption {
          type = lib.types.str;
          default = "panel";
          description = "Database name.";
        };

        user = lib.mkOption {
          type = lib.types.str;
          default = "pterodactyl";
          description = "Database username.";
        };

        passwordFile = lib.mkOption {
          type = lib.types.nullOr lib.types.externalPath;
          default = null;
          description = "File containing the database password.";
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

    config = lib.mkIf cfg.enable (lib.mkMerge [
      {
        assertions = [
          {
            assertion = cfg.appKeyFile != null;
            message = "pterodactyl-panel.appKeyFile must be set when pterodactyl-panel is enabled.";
          }
          {
            assertion = cfg.database.createLocally || cfg.database.passwordFile != null;
            message = "pterodactyl-panel.database.passwordFile must be set when pterodactyl-panel.database.createLocally is false.";
          }
        ];

        users.users.${cfg.user} = {
          isSystemUser = true;
          group = cfg.group;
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
            umask 077
            {
              printf 'APP_KEY=%s\n' "$(tr -d '\r\n' < ${lib.escapeShellArg (toString cfg.appKeyFile)})"
              ${lib.optionalString (!cfg.database.createLocally && cfg.database.passwordFile != null) ''
                printf 'DB_PASSWORD=%s\n' "$(tr -d '\r\n' < ${lib.escapeShellArg (toString cfg.database.passwordFile)})"
              ''}
              ${lib.optionalString (cfg.extraEnvironmentFile != null) ''
                cat ${lib.escapeShellArg (toString cfg.extraEnvironmentFile)}
                printf '\n'
              ''}
            } > ${secretsEnv}
          '';
        };

        systemd.services.pterodactyl-migrate = {
          description = "Pterodactyl database migrations";
          wantedBy = ["multi-user.target"];
          requires = appUnitDeps;
          after =
            appUnitDeps
            ++ ["redis-pterodactyl.service"]
            ++ lib.optional cfg.database.createLocally "mysql.service";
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
          script = "${php}/bin/php artisan migrate --seed --force";
        };

        services.phpfpm.pools.pterodactyl = {
          user = cfg.user;
          group = cfg.group;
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
            ReadWritePaths = [state];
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
      }

      (lib.mkIf cfg.database.createLocally {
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
      })
    ]);
  };
}
