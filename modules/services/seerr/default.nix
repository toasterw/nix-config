{
  flake.modules.nixos.seerr = {lib, ...}: {
    services.seerr = {
      enable = true;
      port = lib.mkDefault 5055;
      openFirewall = lib.mkDefault false;
      stateRevision = 1;
    };
  };
}
