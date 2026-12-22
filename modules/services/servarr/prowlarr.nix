{
  flake.modules.nixos.prowlarr = {lib, ...}: {
    services.prowlarr = {
      enable = true;
      openFirewall = lib.mkDefault false;
    };
  };
}
