{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    vars,
    ...
  }: let
    wgCfg = config.wireguard-server;
    localHosts = [
      "cache.${vars.domain}"
      "panel.${vars.domain}"
      "node.${vars.domain}"
    ];
  in {
    sops.secrets = {
      "acme/env".restartUnits = ["traefik.service"];
      "pangolin/env".restartUnits = ["pangolin.service" "gerbil.service"];
    };

    pangolin.allowedInterfaces =
      [vars.lanInterface]
      ++ lib.optional (wgCfg.enable && wgCfg.peers != []) wgCfg.interfaceName;

    services.pangolin = {
      baseDomain = vars.domain;
      letsEncryptEmail = vars.email;
      dnsProvider = "cloudflare";
      environmentFile = config.sops.secrets."pangolin/env".path;
      settings = {
        domains.domain1.prefer_wildcard_cert = true;
        app = {
          log_level = "info";
          telemetry.anonymous_usage = false;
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

    networking.hosts = {
      ${vars.homelabIpv4} = localHosts;
      ${vars.homelabIpv6} = localHosts;
    };
  };
}
