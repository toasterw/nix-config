{
  config,
  moduleWithSystem,
  ...
}: let
  podmanModule = config.flake.modules.nixos.podman;
in {
  flake.modules.nixos.wings = moduleWithSystem ({inputs', ...}: {
    lib,
    pkgs,
    utils,
    config,
    ...
  }: let
    cfg = config.wings;
    usePodman = cfg.runtime == "podman";
    format = pkgs.formats.yaml {};
    declarative = cfg.settings != null;
    renderedConfig = "/run/wings/config.yml";
    renderedJson = "/run/wings/config.json";
    effectiveConfigFile =
      if declarative
      then renderedConfig
      else cfg.configFile;
    effectiveSettings =
      if declarative
      then
        lib.recursiveUpdate
        (lib.optionalAttrs usePodman {
          docker.log_config = {
            type = "journald";
            config = {};
          };
        })
        cfg.settings
      else {};
    secretsReplacement =
      utils.genJqSecretsReplacement {loadCredential = true;}
      effectiveSettings
      renderedJson;

    netCfg =
      if declarative
      then (cfg.settings.docker.network or {})
      else {};
    netName = netCfg.name or "pterodactyl_nw";
    netIface = "pterodactyl0";
    v4Subnet = netCfg.interfaces.v4.subnet or "172.18.0.0/16";
    v4Gateway = netCfg.interfaces.v4.gateway or "172.18.0.1";
    v6Subnet = netCfg.interfaces.v6.subnet or "fdba:17c8:6c94::/64";
    v6Gateway = netCfg.interfaces.v6.gateway or "fdba:17c8:6c94::1011";
  in {
    key = "flake.modules.nixos.wings";

    imports = [
      podmanModule
    ];

    options.wings = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.settings != null;
        defaultText = lib.literalExpression "config.wings.settings != null";
        description = "Whether to enable Pterodactyl Wings (defaults to true when wings.settings is configured).";
      };

      runtime = lib.mkOption {
        type = lib.types.enum ["podman" "docker"];
        default = "podman";
        description = "Container runtime backing Wings (defaults to podman via podman.socket; set to docker as a rollback escape hatch).";
      };

      settings = lib.mkOption {
        type = lib.types.nullOr format.type;
        default = null;
        description = ''
          Declarative Pterodactyl Wings configuration (rendered to /run/wings/config.yml at service start).
          Any attribute value set to `{ _secret = "/path/to/secret"; }` is loaded at runtime via systemd
          LoadCredential and substituted without entering the Nix store.
          When null, Wings reads `wings.configFile` instead.
        '';
      };

      configFile = lib.mkOption {
        type = lib.types.str;
        default = "/etc/pterodactyl/config.yml";
        description = "Path to the Pterodactyl Wings YAML configuration file (used when `wings.settings` is null).";
      };

      apiPort = lib.mkOption {
        type = lib.types.port;
        default =
          if declarative
          then cfg.settings.api.port or 8080
          else 8080;
        description = "TCP port for the Wings HTTP API.";
      };

      sftpPort = lib.mkOption {
        type = lib.types.port;
        default =
          if declarative
          then cfg.settings.system.sftp.bind_port or 2022
          else 2022;
        description = "TCP port for the Wings built-in SFTP server.";
      };

      openApiFirewall = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Open the Wings API port in the host firewall (keep false when proxying over TLS via Caddy).";
      };

      openSftpFirewall = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Open the Wings built-in SFTP port in the host firewall.";
      };
    };

    config = lib.mkMerge [
      {
        podman = {
          enable = lib.mkDefault (cfg.enable && usePodman);
          addUserToGroup = lib.mkDefault false;
        };
      }
      (lib.mkIf cfg.enable {
        podman.containerInterfaces = lib.optional usePodman netIface;
        virtualisation.podman.dns.interfaces = lib.optional usePodman netIface;

        virtualisation.docker = lib.mkIf (!usePodman) {
          enable = true;
          enableOnBoot = lib.mkOverride 900 true;
        };

        environment.systemPackages = [
          inputs'.wings.packages.default
        ];

        networking.firewall.allowedTCPPorts =
          lib.optional cfg.openApiFirewall cfg.apiPort
          ++ lib.optional cfg.openSftpFirewall cfg.sftpPort;

        systemd.services.wings = {
          description = "Pterodactyl Wings daemon";
          environment = lib.mkIf usePodman {
            DOCKER_HOST = "unix:///run/podman/podman.sock";
          };
          after = [
            (
              if usePodman
              then "podman.socket"
              else "docker.service"
            )
            "network-online.target"
          ];
          wants = ["network-online.target"];
          partOf = lib.optional (!usePodman) "docker.service";
          requires = [
            (
              if usePodman
              then "podman.socket"
              else "docker.service"
            )
          ];
          startLimitIntervalSec = 180;
          startLimitBurst = 30;
          unitConfig = lib.mkIf (!declarative) {
            ConditionPathExists = cfg.configFile;
          };
          # Pre-create pterodactyl_nw under Podman so Wings skips its Docker-only
          # bridge options ("encryption", "com.docker.network.bridge.*") on startup.
          preStart =
            lib.optionalString usePodman ''
              if ! ${lib.getExe config.virtualisation.podman.package} network exists ${lib.escapeShellArg netName}; then
                ${lib.getExe config.virtualisation.podman.package} network create \
                  --driver bridge \
                  --interface-name ${lib.escapeShellArg netIface} \
                  --subnet ${lib.escapeShellArg v4Subnet} \
                  --gateway ${lib.escapeShellArg v4Gateway} \
                  --ipv6 \
                  --subnet ${lib.escapeShellArg v6Subnet} \
                  --gateway ${lib.escapeShellArg v6Gateway} \
                  ${lib.escapeShellArg netName}
              fi
            ''
            + lib.optionalString declarative ''
              umask 0077
              ${secretsReplacement.script}
              ${lib.getExe pkgs.yq-go} -P '${renderedJson}' > '${renderedConfig}'
              rm -f '${renderedJson}'
            '';
          serviceConfig = {
            User = "root";
            ConfigurationDirectory = "pterodactyl";
            RuntimeDirectory = "wings";
            RuntimeDirectoryMode = "0700";
            WorkingDirectory = "/etc/pterodactyl";
            LimitNOFILE = 4096;
            LoadCredential = lib.mkIf declarative secretsReplacement.credentials;
            ExecStart = utils.escapeSystemdExecArgs (
              ["${inputs'.wings.packages.default}/bin/wings"]
              ++ lib.optionals (effectiveConfigFile != "/etc/pterodactyl/config.yml") [
                "--config"
                effectiveConfigFile
              ]
            );
            Restart = "on-failure";
            RestartSec = "5s";
          };
          wantedBy = ["multi-user.target"];
        };
      })
    ];
  });
}
