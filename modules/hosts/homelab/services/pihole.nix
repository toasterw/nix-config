{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    vars,
    ...
  }: let
    wgCfg = config.wireguard-server;
  in {
    services.pihole-web.hostName = "dns.${vars.domain}";

    pihole = {
      allowedSubnets = vars.trustedSubnets;
      allowedInterfaces =
        [vars.lanInterface]
        ++ lib.optional (wgCfg.enable && wgCfg.peers != []) wgCfg.interfaceName;
      disableWebPassword = true;
      webAllowedUids =
        lib.optional (config.services.traefik.enable && config.users.users.traefik.uid != null)
        config.users.users.traefik.uid;
      wildcardRewrites.${vars.domain} = [
        vars.homelabIpv4
        vars.homelabIpv6
      ];
    };
  };
}
