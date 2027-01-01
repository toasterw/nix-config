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
    githubKnownHosts = pkgs.writeText "github-known-hosts" ''
      github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl
    '';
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
          default = cfg.prebuild.tokenFile != null && (cfg.prebuild.targets != [] || cfg.prebuild.substituteTargets != []);
          defaultText = lib.literalExpression "config.attic.prebuild.tokenFile != null && (config.attic.prebuild.targets != [] || config.attic.prebuild.substituteTargets != [])";
          description = "Whether to run a scheduled pre-build job that builds flake targets and pushes them to Attic (defaults to true when tokenFile and at least one target are set).";
        };

        flake = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "github:owner/nix-config";
          description = "Flake URI to build pre-build targets from (required when autoUpdate.enable is false).";
        };

        targets = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          example = [
            "nixosConfigurations.nixos.config.system.build.toplevel"
            "nixosConfigurations.homelab.config.system.build.toplevel"
          ];
          description = "Flake output attributes to build and push to Attic.";
        };

        substituteTargets = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          example = [
            "nixosConfigurations.asahi.config.system.build.toplevel"
          ];
          description = "Flake output attributes to pre-cache binaries for using `--max-jobs 0 --keep-going` without local builds (e.g. foreign-arch hosts); uncached derivations are skipped without failing the job.";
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

        ignoreUpstreamCacheFilter = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Pass `--ignore-upstream-cache-filter` to `attic push` so paths already signed by upstream caches (e.g. cache.nixos.org) are also stored in Attic.";
        };

        extraBuildArgs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "--refresh"
            "--keep-going"
            "--max-jobs"
            "2"
          ];
          description = "Extra flags passed to `nix build` for each pre-build target.";
        };

        autoUpdate = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = cfg.prebuild.autoUpdate.sshKeyFile != null;
            defaultText = lib.literalExpression "config.attic.prebuild.autoUpdate.sshKeyFile != null";
            description = "Run `nix flake update` before pre-building and push the updated flake.lock only if all targets build and push cleanly.";
          };

          repo = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "git@github.com:owner/nix-config.git";
            description = "Git SSH URL of the flake repository to update and push.";
          };

          branch = lib.mkOption {
            type = lib.types.str;
            default = "main";
            description = "Git branch to update and push flake.lock changes to.";
          };

          sshKeyFile = lib.mkOption {
            type = lib.types.nullOr lib.types.externalPath;
            default = null;
            description = "Path to an SSH private deploy key with write access to the repository (sops-nix compatible).";
          };

          privateRepoSshKeyFile = lib.mkOption {
            type = lib.types.nullOr lib.types.externalPath;
            default = null;
            description = "Optional SSH private deploy key (read-only) for a separate private flake input repository (e.g. nix-private).";
          };

          privateRepoHostAlias = lib.mkOption {
            type = lib.types.str;
            default = "github-private";
            description = "SSH Host alias mapped to github.com using privateRepoSshKeyFile (so two GitHub deploy keys can coexist).";
          };

          privateRepo = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "owner/nix-private";
            description = "Optional GitHub owner/repo path rewritten via Git url.<alias>.insteadOf so nix flake update uses privateRepoSshKeyFile while keeping github.com URLs in flake.nix/flake.lock.";
          };

          authorName = lib.mkOption {
            type = lib.types.str;
            default = "builder";
            description = "Git author/committer name for automated flake.lock commits.";
          };

          authorEmail = lib.mkOption {
            type = lib.types.str;
            default = "attic@localhost";
            description = "Git author/committer email for automated flake.lock commits.";
          };

          commitMessage = lib.mkOption {
            type = lib.types.str;
            default = "update lockfile";
            description = "Commit message for automated flake.lock updates.";
          };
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
          inherit (atticCfg) group;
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

      (lib.mkIf cfg.prebuild.enable (let
        autoUpdateCfg = cfg.prebuild.autoUpdate;
        hasPrivateKey = autoUpdateCfg.privateRepoSshKeyFile != null;
        needsSsh = autoUpdateCfg.enable || hasPrivateKey;
        buildArgs =
          cfg.prebuild.extraBuildArgs
          ++ lib.optionals (cfg.prebuild.cores != null) [
            "--cores"
            (toString cfg.prebuild.cores)
          ];
        pushArgs =
          [
            "-j"
            (toString cfg.prebuild.pushJobs)
          ]
          ++ lib.optional cfg.prebuild.ignoreUpstreamCacheFilter "--ignore-upstream-cache-filter";
      in {
        assertions = [
          {
            assertion = !autoUpdateCfg.enable || (autoUpdateCfg.sshKeyFile != null && autoUpdateCfg.repo != null);
            message = "attic.prebuild.autoUpdate.enable requires attic.prebuild.autoUpdate.sshKeyFile and attic.prebuild.autoUpdate.repo to be set.";
          }
          {
            assertion = autoUpdateCfg.enable || cfg.prebuild.flake != null;
            message = "attic.prebuild.flake must be set when attic.prebuild.autoUpdate.enable is false.";
          }
        ];

        boot.binfmt.emulatedSystems = lib.mkIf cfg.prebuild.emulateAarch64 (lib.mkDefault ["aarch64-linux"]);

        nix = {
          settings = {
            min-free = lib.mkDefault (10 * 1024 * 1024 * 1024);
            max-free = lib.mkDefault (30 * 1024 * 1024 * 1024);
            max-substitution-jobs = lib.mkDefault 4;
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
          path =
            [
              config.nix.package
              pkgs.attic-client
              pkgs.coreutils
              pkgs.git
            ]
            ++ lib.optional needsSsh pkgs.openssh;
          environment = {
            HOME = "/run/attic-prebuild";
            XDG_CONFIG_HOME = "/run/attic-prebuild";
            XDG_CACHE_HOME = "/var/cache/attic-prebuild";
          };
          serviceConfig = {
            Type = "exec";
            DynamicUser = true;
            User = "attic-prebuild";
            NoNewPrivileges = true;
            ProtectSystem = "strict";
            ProtectHome = true;
            PrivateTmp = true;
            PrivateDevices = true;
            ProtectKernelTunables = true;
            ProtectKernelModules = true;
            ProtectKernelLogs = true;
            ProtectControlGroups = true;
            CapabilityBoundingSet = "";
            LockPersonality = true;
            RestrictSUIDSGID = true;
            LoadCredential =
              ["token:${toString cfg.prebuild.tokenFile}"]
              ++ lib.optional (autoUpdateCfg.enable && autoUpdateCfg.sshKeyFile != null)
              "deploy-key:${toString autoUpdateCfg.sshKeyFile}"
              ++ lib.optional hasPrivateKey
              "private-deploy-key:${toString autoUpdateCfg.privateRepoSshKeyFile}";
            RuntimeDirectory = "attic-prebuild";
            RuntimeDirectoryMode = "0700";
            CacheDirectory = "attic-prebuild";
            CacheDirectoryMode = "0700";
            StateDirectory = "attic-prebuild";
            StateDirectoryMode = "0700";
            Nice = 19;
            IOSchedulingClass = "idle";
            CPUWeight = 10;
            IOWeight = 10;
            AllowedCPUs = lib.mkIf (cfg.allowedCPUs != null) cfg.allowedCPUs;
          };
          script = ''
            set -uo pipefail
            umask 077
            token="$(tr -d '\r\n' < "$CREDENTIALS_DIRECTORY/token")"
            mkdir -p /run/attic-prebuild/attic
            printf 'default-server = "local"\n\n[servers.local]\nendpoint = "%s"\ntoken = "%s"\n' \
              ${lib.escapeShellArg cfg.prebuild.endpoint} "$token" \
              > /run/attic-prebuild/attic/config.toml

            ${lib.optionalString needsSsh ''
              ssh_config="/run/attic-prebuild/ssh_config"
              {
                ${lib.optionalString autoUpdateCfg.enable ''
                printf 'Host github.com\n  HostName github.com\n  User git\n  IdentityFile %s/deploy-key\n  IdentitiesOnly yes\n  StrictHostKeyChecking yes\n  UserKnownHostsFile %s\n\n' \
                  "$CREDENTIALS_DIRECTORY" ${lib.escapeShellArg (toString githubKnownHosts)}
              ''}
                ${lib.optionalString hasPrivateKey ''
                printf 'Host %s\n  HostName github.com\n  User git\n  IdentityFile %s/private-deploy-key\n  IdentitiesOnly yes\n  StrictHostKeyChecking yes\n  UserKnownHostsFile %s\n\n' \
                  ${lib.escapeShellArg autoUpdateCfg.privateRepoHostAlias} "$CREDENTIALS_DIRECTORY" ${lib.escapeShellArg (toString githubKnownHosts)}
              ''}
              } > "$ssh_config"
              export GIT_SSH_COMMAND="ssh -F $ssh_config"
              export NIX_SSHOPTS="-F $ssh_config"
              ${lib.optionalString (hasPrivateKey && autoUpdateCfg.privateRepo != null) ''
                printf '[url "ssh://git@%s/%s"]\n  insteadOf = ssh://git@github.com/%s\n  insteadOf = git@github.com:%s\n' \
                  ${lib.escapeShellArg autoUpdateCfg.privateRepoHostAlias} \
                  ${lib.escapeShellArg autoUpdateCfg.privateRepo} \
                  ${lib.escapeShellArg autoUpdateCfg.privateRepo} \
                  ${lib.escapeShellArg autoUpdateCfg.privateRepo} \
                  > /run/attic-prebuild/.gitconfig
              ''}
            ''}

            ${
              if autoUpdateCfg.enable
              then ''
                repo_dir="/var/lib/attic-prebuild/repo"
                branch=${lib.escapeShellArg autoUpdateCfg.branch}
                export GIT_AUTHOR_NAME=${lib.escapeShellArg autoUpdateCfg.authorName}
                export GIT_AUTHOR_EMAIL=${lib.escapeShellArg autoUpdateCfg.authorEmail}
                export GIT_COMMITTER_NAME=${lib.escapeShellArg autoUpdateCfg.authorName}
                export GIT_COMMITTER_EMAIL=${lib.escapeShellArg autoUpdateCfg.authorEmail}

                if [ ! -d "$repo_dir/.git" ]; then
                  rm -rf "$repo_dir"
                  git clone --branch "$branch" --single-branch ${lib.escapeShellArg (autoUpdateCfg.repo or "")} "$repo_dir" || exit 1
                fi

                cd "$repo_dir" || exit 1
                git fetch origin "$branch" || exit 1
                git checkout -B "$branch" "origin/$branch" || exit 1
                git clean -fd || exit 1

                echo "==> Updating flake.lock on $branch"
                if ! nix flake update; then
                  echo "ERROR: nix flake update failed" >&2
                  exit 1
                fi

                lock_updated=0
                if ! git diff --quiet -- flake.lock; then
                  lock_updated=1
                  git commit -m ${lib.escapeShellArg autoUpdateCfg.commitMessage} -- flake.lock || exit 1
                else
                  echo "==> flake.lock already up to date"
                fi

                flake_ref="git+file://$repo_dir"
              ''
              else ''
                flake_ref=${lib.escapeShellArg (cfg.prebuild.flake or "")}
              ''
            }

            roots_dir="/var/lib/attic-prebuild/roots"
            mkdir -p "$roots_dir"

            before_store="/run/attic-prebuild/store-before.txt"
            after_store="/run/attic-prebuild/store-after.txt"

            failed=0
            for attr in ${lib.escapeShellArgs cfg.prebuild.targets}; do
              safe_attr="''${attr//[^a-zA-Z0-9._-]/_}"
              out_link="$roots_dir/$safe_attr"
              LC_ALL=C ls -1 /nix/store > "$before_store"
              echo "==> Building $flake_ref#$attr"
              if ! out_str="$(nix build ${lib.escapeShellArgs buildArgs} --out-link "$out_link" --print-out-paths "$flake_ref#$attr")"; then
                echo "ERROR: build failed for $attr" >&2
                failed=1
                LC_ALL=C ls -1 /nix/store > "$after_store"
                new_paths=()
                while IFS= read -r entry; do
                  case "$entry" in
                    ""|.*|*.drv|*.lock|*.chroot|*.check) continue ;;
                  esac
                  p="/nix/store/$entry"
                  [ -e "$p" ] && new_paths+=("$p")
                done < <(LC_ALL=C comm -13 "$before_store" "$after_store")
                if [ "''${#new_paths[@]}" -gt 0 ]; then
                  echo "==> Pushing ''${#new_paths[@]} partial build output(s) from $attr to local:${cfg.prebuild.cache}"
                  for ((i = 0; i < ''${#new_paths[@]}; i += 200)); do
                    attic push ${lib.escapeShellArgs pushArgs} ${lib.escapeShellArg "local:${cfg.prebuild.cache}"} "''${new_paths[@]:i:200}" || \
                      echo "WARN: partial push batch failed for $attr" >&2
                  done
                fi
                continue
              fi
              mapfile -t outs <<< "$out_str"
              if [ "''${#outs[@]}" -eq 0 ] || [ -z "''${outs[0]}" ]; then
                echo "ERROR: no store outputs for $attr" >&2
                failed=1
                continue
              fi
              echo "==> Pushing ''${#outs[@]} output(s) to local:${cfg.prebuild.cache}"
              if ! attic push ${lib.escapeShellArgs pushArgs} ${lib.escapeShellArg "local:${cfg.prebuild.cache}"} "''${outs[@]}"; then
                echo "ERROR: push failed for $attr" >&2
                failed=1
              fi
            done

            for attr in ${lib.escapeShellArgs cfg.prebuild.substituteTargets}; do
              LC_ALL=C ls -1 /nix/store > "$before_store"
              echo "==> Pre-caching binaries for $flake_ref#$attr (no local builds)"
              nix build --refresh --keep-going --max-jobs 0 --no-link "$flake_ref#$attr" || true
              LC_ALL=C ls -1 /nix/store > "$after_store"
              new_paths=()
              while IFS= read -r entry; do
                case "$entry" in
                  ""|.*|*.drv|*.lock|*.chroot|*.check) continue ;;
                esac
                p="/nix/store/$entry"
                [ -e "$p" ] && new_paths+=("$p")
              done < <(LC_ALL=C comm -13 "$before_store" "$after_store")
              if [ "''${#new_paths[@]}" -gt 0 ]; then
                echo "==> Pushing ''${#new_paths[@]} substituted binary path(s) from $attr to local:${cfg.prebuild.cache}"
                for ((i = 0; i < ''${#new_paths[@]}; i += 200)); do
                  attic push ${lib.escapeShellArgs pushArgs} ${lib.escapeShellArg "local:${cfg.prebuild.cache}"} "''${new_paths[@]:i:200}" || \
                    echo "WARN: substitute push batch failed for $attr" >&2
                done
              fi
            done

            ${lib.optionalString autoUpdateCfg.enable ''
              if [ "$lock_updated" -eq 1 ]; then
                if [ "$failed" -eq 0 ]; then
                  echo "==> All targets built and pushed; pushing updated flake.lock to origin/$branch"
                  git fetch origin "$branch"
                  if ! git rebase "origin/$branch"; then
                    git rebase --abort || true
                    echo "ERROR: failed to rebase flake.lock update onto origin/$branch" >&2
                    exit 1
                  fi
                  if ! git push origin "HEAD:refs/heads/$branch"; then
                    echo "ERROR: failed to push flake.lock update to origin/$branch" >&2
                    exit 1
                  fi
                else
                  echo "WARN: skipping flake.lock push because one or more targets failed" >&2
                fi
              fi
            ''}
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
      }))
    ];
  };
}
