let
  vars = import ../_vars.nix;
in {
  flake.modules.nixos."hosts/homelab" = {
    pihole = {
      allowedSubnets = vars.trustedSubnets;
      webHostName = "dns.${vars.domain}";
      webBindAddress = "127.0.0.1:8053";
      disableWebPassword = true;
      wildcardRewrites.${vars.domain} = [
        vars.homelabIpv4
        vars.homelabIpv6
      ];
    };
  };
}
