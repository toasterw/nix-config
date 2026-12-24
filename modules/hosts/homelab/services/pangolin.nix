{
  flake.modules.nixos."hosts/homelab" = {
    config,
    vars,
    ...
  }: {
    sops.secrets = {
      "acme/env".restartUnits = ["traefik.service"];
      "pangolin/env".restartUnits = ["pangolin.service" "gerbil.service"];
    };

    services.pangolin = {
      baseDomain = vars.domain;
      letsEncryptEmail = vars.email;
      dnsProvider = "cloudflare";
      environmentFile = config.sops.secrets."pangolin/env".path;
      settings = {
        domains.domain1.prefer_wildcard_cert = true;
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
      environmentFiles = [config.sops.secrets."acme/env".path];
    };

    networking.hosts.${vars.homelabIpv4} = [
      "cache.${vars.domain}"
      "panel.${vars.domain}"
      "node.${vars.domain}"
    ];
  };
}
