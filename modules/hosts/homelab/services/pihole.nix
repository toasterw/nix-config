{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    vars,
    ...
  }: let
    wgCfg = config.wireguard-server;
  in {
    pihole = {
      allowedSubnets = vars.trustedSubnets;
      allowedInterfaces = [vars.lanInterface] ++ lib.optional wgCfg.enable wgCfg.interfaceName;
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
