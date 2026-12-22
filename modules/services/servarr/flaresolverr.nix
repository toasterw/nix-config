{
  flake.modules.nixos.flaresolverr = {lib, ...}: {
    services.flaresolverr = {
      enable = true;
      openFirewall = lib.mkDefault false;
    };
  };
}
