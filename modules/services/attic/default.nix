{
  flake.modules.nixos.attic = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.attic;
    atticCfg = config.services.atticd;
    storageType = atticCfg.settings.storage.type or "";
    storagePath = atticCfg.settings.storage.path or null;
    isCustomLocalStorage =
      storageType
      == "local"
      && storagePath != null
      && storagePath != "/var/lib/atticd"
      && !(lib.hasPrefix "/var/lib/atticd/" storagePath);
    usesLocalAtticd =
      atticCfg.enable
      && (
        lib.hasInfix "127.0.0.1" cfg.prebuild.endpoint
        || lib.hasInfix "localhost" cfg.prebuild.endpoint
        || lib.hasInfix "[::1]" cfg.prebuild.endpoint
      );
  in {
    key = "flake.modules.nixos.attic";

    options.attic = {
      allowedCPUs = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "6-11,18-23";
        description = "Optional systemd AllowedCPUs cpuset (e.g. a single CCD) applied to atticd, attic-prebuild, and nix-daemon.";
      };

      prebuild = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.prebuild.tokenFile != null && cfg.prebuild.targets != [];
        defaultText = lib.literalExpression "config.attic.prebuild.tokenFile != null && config.attic.prebuild.targets != []";
        description = "Whether to run a scheduled pre-build job that builds flake targets and pushes them to Attic (defaults to true when both tokenFile and targets are set).";
      };

      flake = lib.mkOption {
        type = lib.types.str;
        default = "github:toasterw/nix-config";
        description = "Flake URI to build pre-build targets from.";
      };

      targets = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        example = [
          "nixosConfigurations.nixos.config.system.build.toplevel"
          "nixosConfigurations.asahi.config.system.build.toplevel"
        ];
        description = "Flake output attributes to build and push to Attic.";
      };

      cache = lib.mkOption {
        type = lib.types.str;
        default = "homelab";
        description = "Attic cache name to push pre-built closures into.";
      };

      endpoint = lib.mkOption {
        type = lib.types.str;
        default = "http://${atticCfg.settings.listen}";
        defaultText = lib.literalExpression ''"http://''${config.services.atticd.settings.listen}"'';
        description = "Attic server URL used by the pre-build job.";
      };

      tokenFile = lib.mkOption {
        type = lib.types.nullOr lib.types.externalPath;
        default = null;
        description = "Path to a file containing the raw Attic push token (sops-nix compatible).";
      };

      dates = lib.mkOption {
        type = lib.types.str;
        default = "04:00";
        description = "systemd.time OnCalendar schedule for the pre-build timer.";
      };

      emulateAarch64 = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable aarch64-linux binfmt emulation so x86_64 hosts can pre-build ARM targets.";
      };

      cores = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        example = 6;
        description = "Optional per-derivation --cores limit passed to `nix build`.";
      };

      pushJobs = lib.mkOption {
        type = lib.types.ints.positive;
        default = 4;
        description = "Maximum parallel upload jobs (-j) passed to `attic push`.";
      };

      extraBuildArgs = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "--refresh"
          "--max-jobs"
          "2"
          "--option"
          "max-substitution-jobs"
          "4"
        ];
        description = "Extra flags passed to `nix build` for each pre-build target.";
      };
      };
    };

    config = lib.mkMerge [
      {
        services.atticd = {
          enable = lib.mkDefault (atticCfg.environmentFile != null);
          settings = {
            listen = lib.mkDefault "127.0.0.1:8085";
            database.url = lib.mkOverride 900 "postgresql:///${atticCfg.user}?host=/run/postgresql&user=${atticCfg.user}";
            garbage-collection = {
              interval = lib.mkDefault "12 hours";
              default-retention-period = lib.mkDefault "30 days";
            };
          };
        };
      }

      (lib.mkIf atticCfg.enable {
        environment.systemPackages = [pkgs.attic-client];

        # Static system user/group so ZFS dataset ownership persists and PostgreSQL peer auth works reliably.
        users.users.${atticCfg.user} = {
          isSystemUser = true;
          group = atticCfg.group;
        };
        users.groups.${atticCfg.group} = {};

        services.postgresql = {
          enable = true;
          ensureDatabases = [atticCfg.user];
          ensureUsers = [
            {
              name = atticCfg.user;
              ensureDBOwnership = true;
            }
          ];
        };

        systemd.services.atticd = {
          serviceConfig = {
            DynamicUser = lib.mkForce false;
            AllowedCPUs = lib.mkIf (cfg.allowedCPUs != null) cfg.allowedCPUs;
          };
          unitConfig = lib.mkIf isCustomLocalStorage (
            {
              RequiresMountsFor = [storagePath];
            }
            // lib.optionalAttrs (lib.hasPrefix "/mnt/" storagePath) {
              ConditionPathIsMountPoint = storagePath;
            }
          );
        };

        # Use `z` (not `d`) so we never create a stray directory on the root disk if a ZFS dataset is unmounted.
        systemd.tmpfiles.rules =
          lib.optional isCustomLocalStorage "z '${storagePath}' 0750 ${atticCfg.user} ${atticCfg.group} -";
      })

      (lib.mkIf cfg.prebuild.enable {
        boot.binfmt.emulatedSystems = lib.mkIf cfg.prebuild.emulateAarch64 (lib.mkDefault ["aarch64-linux"]);

        nix = {
          settings = {
            min-free = lib.mkDefault (10 * 1024 * 1024 * 1024);
            max-free = lib.mkDefault (30 * 1024 * 1024 * 1024);
          };
          gc = {
            automatic = lib.mkDefault true;
            dates = lib.mkDefault "weekly";
            options = lib.mkDefault "--delete-older-than 14d";
          };
        };

        systemd.services.nix-daemon.serviceConfig = {
          Nice = lib.mkDefault 10;
          CPUWeight = lib.mkDefault 20;
          IOWeight = lib.mkDefault 20;
          AllowedCPUs = lib.mkIf (cfg.allowedCPUs != null) cfg.allowedCPUs;
        };

        systemd.services.attic-prebuild = {
          description = "Pre-build Nix flake targets and push closures to Attic";
          after = ["network-online.target"] ++ lib.optional usesLocalAtticd "atticd.service";
          wants = ["network-online.target"];
          requires = lib.optional usesLocalAtticd "atticd.service";
          path = [
            config.nix.package
            pkgs.attic-client
            pkgs.coreutils
            pkgs.git
          ];
          environment.XDG_CONFIG_HOME = "/run/attic-prebuild";
          serviceConfig = {
            Type = "oneshot";
            LoadCredential = ["token:${toString cfg.prebuild.tokenFile}"];
            RuntimeDirectory = "attic-prebuild";
            RuntimeDirectoryMode = "0700";
            Nice = 19;
            IOSchedulingClass = "idle";
            CPUWeight = 10;
            IOWeight = 10;
            AllowedCPUs = lib.mkIf (cfg.allowedCPUs != null) cfg.allowedCPUs;
          };
          script = let
            buildArgs =
              cfg.prebuild.extraBuildArgs
              ++ lib.optionals (cfg.prebuild.cores != null) [
                "--cores"
                (toString cfg.prebuild.cores)
              ];
          in ''
            set -uo pipefail
            token="$(tr -d '\r\n' < "$CREDENTIALS_DIRECTORY/token")"
            attic login local ${lib.escapeShellArg cfg.prebuild.endpoint} "$token"

            failed=0
            for attr in ${lib.escapeShellArgs cfg.prebuild.targets}; do
              echo "==> Building ${cfg.prebuild.flake}#$attr"
              if ! mapfile -t outs < <(nix build ${lib.escapeShellArgs buildArgs} --no-link --print-out-paths ${lib.escapeShellArg cfg.prebuild.flake}"#$attr"); then
                echo "ERROR: build failed for $attr" >&2
                failed=1
                continue
              fi
              if [ "''${#outs[@]}" -eq 0 ]; then
                echo "ERROR: no store outputs for $attr" >&2
                failed=1
                continue
              fi
              echo "==> Pushing ''${#outs[@]} output(s) to local:${cfg.prebuild.cache}"
              if ! attic push -j ${toString cfg.prebuild.pushJobs} ${lib.escapeShellArg "local:${cfg.prebuild.cache}"} "''${outs[@]}"; then
                echo "ERROR: push failed for $attr" >&2
                failed=1
              fi
            done
            exit "$failed"
          '';
        };

        systemd.timers.attic-prebuild = {
          description = "Scheduled Attic pre-build timer";
          wantedBy = ["timers.target"];
          timerConfig = {
            OnCalendar = cfg.prebuild.dates;
            RandomizedDelaySec = "15m";
            Persistent = false;
          };
        };
      })
    ];
  };
}
