{config, ...}: let
  podmanModule = config.flake.modules.nixos.podman;
in {
  flake.modules.nixos.tracearr = {
    lib,
    config,
    ...
  }: let
    cfg = config.tracearr;
    networkName = "tracearr-net";
    networkUnit = "podman-network-${networkName}";
  in {
    key = "flake.modules.nixos.tracearr";

    imports = [podmanModule];

    options.tracearr = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.environmentFile != null;
        defaultText = lib.literalExpression "config.tracearr.environmentFile != null";
        description = "Whether to run Tracearr (with TimescaleDB and Redis) via OCI containers.";
      };

      bindAddress = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Host IP address to bind the Tracearr HTTP port to.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 3020;
        description = "Host port mapped to Tracearr's internal port 3000.";
      };

      dataDir = lib.mkOption {
        type = lib.types.str;
        default = "/var/lib/tracearr";
        description = "Persistent data directory for TimescaleDB, Redis, and Tracearr backups.";
      };

      cacheDir = lib.mkOption {
        type = lib.types.str;
        default = "/var/cache/tracearr";
        description = "Cache directory for Tracearr image cache.";
      };

      corsOrigin = lib.mkOption {
        type = lib.types.str;
        default = "*";
        description = "Allowed CORS origin for Tracearr.";
      };

      environmentFile = lib.mkOption {
        type = lib.types.nullOr lib.types.externalPath;
        default = null;
        description = ''
          Environment file containing POSTGRES_PASSWORD, DATABASE_URL, JWT_SECRET, and COOKIE_SECRET (sops-nix compatible).
        '';
      };

      image = lib.mkOption {
        type = lib.types.str;
        default = "ghcr.io/connorgallopo/tracearr:latest";
        description = "Tracearr container image.";
      };

      timescaleImage = lib.mkOption {
        type = lib.types.str;
        default = "docker.io/timescale/timescaledb-ha:pg18.4-ts2.29.1";
        description = "TimescaleDB HA container image.";
      };

      redisImage = lib.mkOption {
        type = lib.types.str;
        default = "docker.io/library/redis:8.12.2-alpine";
        description = "Redis container image.";
      };
    };

    config = lib.mkIf cfg.enable {
      virtualisation.oci-containers = {
        backend = lib.mkDefault "podman";
        containers = {
          tracearr-db = {
            image = cfg.timescaleImage;
            cmd = [
              "postgres"
              "-c"
              "timescaledb.license=timescale"
              "-c"
              "timescaledb.max_tuples_decompressed_per_dml_transaction=100000"
              "-c"
              "max_locks_per_transaction=4096"
              "-c"
              "timescaledb.telemetry_level=off"
              "-c"
              "max_connections=150"
            ];
            environment = {
              POSTGRES_USER = "tracearr";
              POSTGRES_DB = "tracearr";
            };
            environmentFiles = lib.optional (cfg.environmentFile != null) cfg.environmentFile;
            volumes = [
              "${cfg.dataDir}/timescale:/home/postgres/pgdata/data"
            ];
            extraOptions = [
              "--network=${networkName}"
              "--network-alias=timescale"
              "--shm-size=512m"
              "--ulimit=nofile=65536:65536"
              "--security-opt=no-new-privileges"
            ];
          };

          tracearr-redis = {
            image = cfg.redisImage;
            cmd = ["redis-server" "--appendonly" "yes"];
            volumes = [
              "${cfg.dataDir}/redis:/data"
            ];
            extraOptions = [
              "--network=${networkName}"
              "--network-alias=redis"
              "--security-opt=no-new-privileges"
            ];
          };

          tracearr = {
            inherit (cfg) image;
            dependsOn = [
              "tracearr-db"
              "tracearr-redis"
            ];
            ports = [
              "${cfg.bindAddress}:${toString cfg.port}:3000"
            ];
            environment = {
              NODE_ENV = "production";
              HOST = "0.0.0.0";
              TZ = config.time.timeZone or "UTC";
              REDIS_URL = "redis://redis:6379";
              CORS_ORIGIN = cfg.corsOrigin;
              TRUST_PROXY = "true";
              LOG_LEVEL = "info";
            };
            environmentFiles = lib.optional (cfg.environmentFile != null) cfg.environmentFile;
            volumes = [
              "${cfg.dataDir}/backups:/data/backup"
              "${cfg.cacheDir}/images:/data/tracearr/image-cache"
            ];
            extraOptions = [
              "--network=${networkName}"
              "--security-opt=no-new-privileges"
            ];
          };
        };
      };

      # Container-internal numeric UIDs (timescaledb-ha postgres=1000, redis-alpine=999, tracearr=1001).
      # Preserved as numeric UIDs to match existing bind-mounted container data without userns remapping.
      systemd.tmpfiles.rules = [
        "d ${cfg.dataDir} 0755 root root -"
        "d ${cfg.dataDir}/timescale 0700 1000 1000 -"
        "d ${cfg.dataDir}/redis 0750 999 999 -"
        "d ${cfg.dataDir}/backups 0750 1001 1001 -"
        "d ${cfg.cacheDir} 0755 root root -"
        "d ${cfg.cacheDir}/images 0750 1001 1001 -"
      ];

      systemd.services = {
        ${networkUnit} = {
          description = "Create Podman network ${networkName} for Tracearr";
          after = ["network-online.target"];
          wants = ["network-online.target"];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          path = [config.virtualisation.podman.package];
          script = ''
            podman network exists ${lib.escapeShellArg networkName} \
              || podman network create ${lib.escapeShellArg networkName}
          '';
        };

        podman-tracearr-db = {
          after = ["${networkUnit}.service"];
          requires = ["${networkUnit}.service"];
          unitConfig.RequiresMountsFor = [cfg.dataDir];
        };
        podman-tracearr-redis = {
          after = ["${networkUnit}.service"];
          requires = ["${networkUnit}.service"];
          unitConfig.RequiresMountsFor = [cfg.dataDir];
        };
        podman-tracearr = {
          after = ["${networkUnit}.service"];
          requires = ["${networkUnit}.service"];
          unitConfig.RequiresMountsFor = [
            cfg.dataDir
            cfg.cacheDir
          ];
        };
      };
    };
  };
}
