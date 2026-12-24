{
  flake.modules.nixos.servarr = {
    config,
    lib,
    ...
  }: {
    users.groups = {
      media = lib.mkDefault {};
      flaresolverr.gid = lib.mkDefault 819;
    };

    users.users.flaresolverr = {
      uid = lib.mkDefault 819;
      isSystemUser = true;
      group = "flaresolverr";
    };

    services = {
      sonarr = {
        enable = true;
        group = lib.mkDefault "media";
        openFirewall = lib.mkDefault false;
      };

      radarr = {
        enable = true;
        group = lib.mkDefault "media";
        openFirewall = lib.mkDefault false;
      };

      prowlarr = {
        enable = true;
        openFirewall = lib.mkDefault false;
      };

      bazarr = {
        enable = true;
        group = lib.mkDefault "media";
        openFirewall = lib.mkDefault false;
      };

      recyclarr = {
        enable = lib.mkDefault (config.services.recyclarr.configuration != {});
        schedule = lib.mkDefault "daily";
      };

      flaresolverr = {
        enable = true;
        openFirewall = lib.mkDefault false;
      };
    };

    systemd.services = {
      sonarr.serviceConfig = {
        UMask = lib.mkForce "0002";
        # Keep /var/lib/sonarr private so config.xml (API key) is not world/group-readable.
        StateDirectoryMode = "0700";
      };

      radarr.serviceConfig.UMask = lib.mkForce "0002";

      bazarr.serviceConfig.UMask = lib.mkForce "0002";

      flaresolverr = {
        environment.HOST = lib.mkDefault "127.0.0.1";
        serviceConfig = {
          DynamicUser = lib.mkForce false;
          User = "flaresolverr";
          Group = "flaresolverr";
        };
      };
    };

    # Prevent headless Chromium SSRF to localhost admin services while allowing
    # Selenium/chromedriver ephemeral localhost IPC (ip_local_port_range).
    # Use the numeric UID so build-time `nft -c` validation succeeds in the sandbox.
    networking.nftables.tables.flaresolverr-egress = lib.mkIf config.networking.nftables.enable {
      family = "inet";
      content = ''
        chain output {
          type filter hook output priority filter; policy accept;
          meta skuid ${toString config.users.users.flaresolverr.uid} oifname "lo" ct state new tcp dport 32768-60999 accept
          meta skuid ${toString config.users.users.flaresolverr.uid} oifname "lo" ct state new drop
        }
      '';
    };
  };
}
