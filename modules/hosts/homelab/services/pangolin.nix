let
  vars = import ../_vars.nix;
in {
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    ...
  }: let
    hasSecret = name: config.sops.secrets ? ${name};
  in {
    services.pangolin = {
      baseDomain = vars.domain;
      letsEncryptEmail = vars.email;
      dnsProvider = "cloudflare";
      environmentFile = lib.mkIf (hasSecret "pangolin/env") config.sops.secrets."pangolin/env".path;
      settings = {
        domains.domain1.prefer_wildcard_cert = hasSecret "acme/env";
        app = {
          log_level = "info";
          telemetry.anonymous_usage = true;
        };
        server.cors = {
          origins = ["https://pangolin.${vars.domain}"];
          methods = [
            "GET"
            "POST"
            "PUT"
            "DELETE"
            "PATCH"
          ];
          allowed_headers = [
            "X-CSRF-Token"
            "Content-Type"
          ];
          credentials = false;
        };
        flags = {
          require_email_verification = false;
          disable_signup_without_invite = true;
          disable_user_create_org = false;
          allow_raw_resources = true;
        };
      };
    };

    services.traefik = {
      environmentFiles = lib.mkIf (hasSecret "acme/env") [config.sops.secrets."acme/env".path];
      staticConfigOptions.serversTransport.insecureSkipVerify = true;
    };

    networking.hosts."192.168.2.10" = [
      "cache.${vars.domain}"
      "panel.${vars.domain}"
      "node.${vars.domain}"
    ];

    pangolin.localRoutes = {
      allowedSubnets = vars.trustedSubnets ++ ["127.0.0.1/32" "::1/128"];
      routes = {
        sonarr.upstream = "127.0.0.1:8989";
        radarr.upstream = "127.0.0.1:7878";
        prowlarr.upstream = "127.0.0.1:9696";
        bazarr.upstream = "127.0.0.1:6767";
        qbit.upstream = "10.200.0.2:8080";
        cache = {
          upstream = "127.0.0.1:8085";
          lanOnly = false;
        };
        dns.upstream = "127.0.0.1:8053";
      };
    };
  };
}
