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
      environmentFile = lib.mkIf (hasSecret "pangolin/env") config.sops.secrets."pangolin/env".path;
      settings = {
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

    services.traefik.staticConfigOptions.serversTransport.insecureSkipVerify = true;

    pangolin.localRoutes.allowedSubnets = vars.trustedSubnets;
  };
}
