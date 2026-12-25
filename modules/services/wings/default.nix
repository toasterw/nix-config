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
    format = pkgs.formats.yaml {};
    renderedConfig = "/run/wings/config.yml";
    renderedJson = "/run/wings/config.json";
    effectiveSettings = lib.recursiveUpdate {
      docker.log_config = {
        type = "journald";
        config = {};
      };
    } (cfg.settings or {});
    secretsReplacement =
      utils.genJqSecretsReplacement {loadCredential = true;}
      effectiveSettings
      renderedJson;

    netCfg = (cfg.settings or {}).docker.network or {};
    netName = netCfg.name or "pterodactyl_nw";
    netIface = "pterodactyl0";
    v4Subnet = netCfg.interfaces.v4.subnet or "172.18.0.0/16";
    v4Gateway = netCfg.interfaces.v4.gateway or "172.18.0.1";
    v6Subnet = netCfg.interfaces.v6.subnet or "fdba:17c8:6c94::/64";
    v6Gateway = netCfg.interfaces.v6.gateway or "fdba:17c8:6c94::1011";

    fwPorts = lib.unique (
      lib.optional cfg.openApiFirewall cfg.apiPort
      ++ lib.optional cfg.openSftpFirewall cfg.sftpPort
    );
    uniqueIfaces = lib.unique cfg.allowedInterfaces;
    hasScopedIfaces = uniqueIfaces != [];
    iifPrefix =
      if builtins.length uniqueIfaces == 1
      then ''iifname "${builtins.head uniqueIfaces}" ''
      else "iifname { ${lib.concatMapStringsSep ", " (i: ''"${i}"'') uniqueIfaces} } ";
    formatPorts = ports:
      if builtins.length ports == 1
      then toString (builtins.head ports)
      else "{ ${lib.concatMapStringsSep ", " toString ports} }";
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

      settings = lib.mkOption {
        type = lib.types.nullOr format.type;
        default = null;
        description = ''
          Declarative Pterodactyl Wings configuration (rendered to /run/wings/config.yml at service start).
          Any attribute value set to `{ _secret = "/path/to/secret"; }` is loaded at runtime via systemd
          LoadCredential and substituted without entering the Nix store.
        '';
      };

      apiPort = lib.mkOption {
        type = lib.types.port;
        default = (cfg.settings or {}).api.port or 8080;
        description = "TCP port for the Wings HTTP API.";
      };

      sftpPort = lib.mkOption {
        type = lib.types.port;
        default = (cfg.settings or {}).system.sftp.bind_port or 2022;
        description = "TCP port for the Wings built-in SFTP server.";
      };

      openApiFirewall = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Open the Wings API port in the host firewall (keep false when proxying over TLS via a reverse proxy).";
      };

      openSftpFirewall = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Open the Wings built-in SFTP port in the host firewall.";
      };

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Optional input interfaces scoping Wings firewall ports instead of opening them on every interface.";
      };
    };

    config = lib.mkMerge [
      {
        podman = {
          enable = lib.mkDefault cfg.enable;
          addUserToGroup = lib.mkDefault false;
        };
      }
      (lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = cfg.settings != null;
            message = "wings.settings must be set when wings is enabled.";
          }
          {
            assertion = (hasScopedIfaces && fwPorts != []) -> config.networking.nftables.enable;
            message = "wings.allowedInterfaces requires networking.nftables.enable = true.";
          }
        ];

        podman.containerInterfaces = [netIface];
        virtualisation.podman.dns.interfaces = [netIface];

        environment.systemPackages = [
          inputs'.wings.packages.default
        ];

        networking.firewall = lib.mkMerge [
          (lib.mkIf (!hasScopedIfaces && fwPorts != []) {
            allowedTCPPorts = fwPorts;
          })
          (lib.mkIf (hasScopedIfaces && fwPorts != []) {
            extraInputRules = "${iifPrefix}tcp dport ${formatPorts fwPorts} accept";
          })
        ];

        systemd.services.wings = {
          description = "Pterodactyl Wings daemon";
          environment = {
            DOCKER_HOST = "unix:///run/podman/podman.sock";
          };
          after = [
            "podman.socket"
            "network-online.target"
          ];
          wants = ["network-online.target"];
          requires = ["podman.socket"];
          startLimitIntervalSec = 180;
          startLimitBurst = 30;
          # Pre-create pterodactyl_nw under Podman so Wings skips its Docker-only
          # bridge options ("encryption", "com.docker.network.bridge.*") on startup.
          preStart = ''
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
            ProtectHome = true;
            ProtectKernelModules = true;
            ProtectKernelTunables = true;
            LoadCredential = secretsReplacement.credentials;
            ExecStart = utils.escapeSystemdExecArgs [
              "${inputs'.wings.packages.default}/bin/wings"
              "--config"
              renderedConfig
            ];
            Restart = "on-failure";
            RestartSec = "5s";
          };
          wantedBy = ["multi-user.target"];
        };
      })
    ];
  });
}
