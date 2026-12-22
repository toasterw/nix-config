{
  config,
  moduleWithSystem,
  ...
}: let
  dockerModule = config.flake.modules.nixos.docker;
in {
  flake.modules.nixos.wings = moduleWithSystem ({inputs', ...}: {
    lib,
    pkgs,
    utils,
    config,
    ...
  }: let
    cfg = config.wings;
    format = pkgs.formats.yaml {};
    declarative = cfg.settings != null;
    renderedConfig = "/run/wings/config.yml";
    renderedJson = "/run/wings/config.json";
    effectiveConfigFile =
      if declarative
      then renderedConfig
      else cfg.configFile;
    secretsReplacement =
      utils.genJqSecretsReplacement {loadCredential = true;}
      (cfg.settings or {})
      renderedJson;
  in {
    key = "flake.modules.nixos.wings";

    imports = [
      dockerModule
    ];

    options.wings = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.settings != null;
        defaultText = lib.literalExpression "config.wings.settings != null";
        description = "Whether to enable Pterodactyl Wings (defaults to true when wings.settings is configured).";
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
        docker = {
          enable = lib.mkDefault cfg.enable;
          addUserToGroup = lib.mkDefault false;
        };
      }
      (lib.mkIf cfg.enable {
        # Override docker module's mkDefault false (1000) while remaining host-overridable.
        virtualisation.docker.enableOnBoot = lib.mkOverride 900 true;

        environment.systemPackages = [
          inputs'.wings.packages.default
        ];

        networking.firewall.allowedTCPPorts =
          lib.optional cfg.openApiFirewall cfg.apiPort
          ++ lib.optional cfg.openSftpFirewall cfg.sftpPort;

        systemd.services.wings = {
          description = "Pterodactyl Wings daemon";
          after = [
            "docker.service"
            "network-online.target"
          ];
          wants = ["network-online.target"];
          partOf = ["docker.service"];
          requires = ["docker.service"];
          startLimitIntervalSec = 180;
          startLimitBurst = 30;
          unitConfig = lib.mkIf (!declarative) {
            ConditionPathExists = cfg.configFile;
          };
          preStart = lib.mkIf declarative ''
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
