{
  flake.modules.nixos.servarr = {
    config,
    lib,
    ...
  }: let
    formatSet = xs:
      if builtins.length xs == 1
      then toString (builtins.head xs)
      else "{ ${lib.concatMapStringsSep ", " toString xs} }";

    servarrPorts = lib.unique (
      lib.optional config.services.sonarr.enable config.services.sonarr.settings.server.port
      ++ lib.optional config.services.radarr.enable config.services.radarr.settings.server.port
      ++ lib.optional config.services.prowlarr.enable config.services.prowlarr.settings.server.port
      ++ lib.optional config.services.bazarr.enable config.services.bazarr.settings.general.port
    );

    allowedLocalUids = lib.unique (
      [0]
      ++ lib.concatMap (
        u:
          lib.optional (config.users.users ? ${u} && config.users.users.${u}.uid != null) config.users.users.${u}.uid
      ) [
        "traefik"
        "sonarr"
        "radarr"
        "prowlarr"
        "bazarr"
        "recyclarr"
        "seerr"
      ]
    );
  in {
    users.groups = {
      media = lib.mkDefault {};
      flaresolverr.gid = lib.mkDefault 819;
      recyclarr.gid = lib.mkDefault 821;
      prowlarr.gid = lib.mkDefault 822;
    };

    users.users = {
      flaresolverr = {
        uid = lib.mkDefault 819;
        isSystemUser = true;
        group = "flaresolverr";
      };
      bazarr.uid = lib.mkDefault 820;
      recyclarr.uid = lib.mkDefault 821;
      prowlarr = {
        uid = lib.mkDefault 822;
        isSystemUser = true;
        group = "prowlarr";
        home = config.services.prowlarr.dataDir;
      };
    };

    services = {
      sonarr = {
        enable = true;
        group = lib.mkDefault "media";
      };

      radarr = {
        enable = true;
        group = lib.mkDefault "media";
      };

      prowlarr.enable = true;

      bazarr = {
        enable = true;
        group = lib.mkDefault "media";
      };

      recyclarr.enable = lib.mkDefault (config.services.recyclarr.configuration != {});

      flaresolverr.enable = true;
    };

    systemd.services = {
      sonarr.serviceConfig = {
        UMask = lib.mkForce "0002";
        # Keep /var/lib/sonarr private so config.xml (API key) is not world/group-readable.
        StateDirectoryMode = "0700";
      };

      radarr.serviceConfig.UMask = lib.mkForce "0002";

      bazarr.serviceConfig.UMask = lib.mkForce "0002";

      # Use a static UID (instead of DynamicUser) so nftables `meta skuid` can match prowlarr
      # at build-time `nft -c` validation while preserving equivalent systemd sandboxing.
      prowlarr = {
        unitConfig.RequiresMountsFor = lib.mkForce [config.services.prowlarr.dataDir];
        serviceConfig = {
          DynamicUser = lib.mkForce false;
          User = "prowlarr";
          Group = "prowlarr";
          StateDirectoryMode = "0700";
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
          RemoveIPC = true;
          NoNewPrivileges = true;
          CapabilityBoundingSet = "";
        };
      };

      flaresolverr = {
        environment.HOST = lib.mkDefault "127.0.0.1";
        serviceConfig = {
          DynamicUser = lib.mkForce false;
          User = "flaresolverr";
          Group = "flaresolverr";
          # Restore sandboxing directives previously implied by upstream DynamicUser = true.
          ProtectSystem = "strict";
          PrivateTmp = true;
          RemoveIPC = true;
        };
      };
    };

    # Use numeric UIDs in nftables tables so build-time `nft -c` validation succeeds in the sandbox.
    networking.nftables.tables = lib.mkIf config.networking.nftables.enable {
      # Prevent headless Chromium SSRF to localhost admin services while allowing
      # Selenium/chromedriver ephemeral localhost IPC (ip_local_port_range).
      flaresolverr-egress = {
        family = "inet";
        content = ''
          chain output {
            type filter hook output priority filter; policy accept;
            meta skuid ${toString config.users.users.flaresolverr.uid} oifname "lo" ct state new tcp dport 32768-60999 accept
            meta skuid ${toString config.users.users.flaresolverr.uid} oifname "lo" ct state new drop
          }
        '';
      };

      # Restrict localhost access to External/no-auth *arr WebUIs to Pangolin/Traefik and *arr peers.
      servarr-localhost-guard = lib.mkIf (servarrPorts != []) {
        family = "inet";
        content = ''
          chain output {
            type filter hook output priority filter; policy accept;
            oifname "lo" ct state new tcp dport ${formatSet servarrPorts} meta skuid ${formatSet allowedLocalUids} accept
            oifname "lo" ct state new tcp dport ${formatSet servarrPorts} drop
          }
        '';
      };
    };
  };
}
