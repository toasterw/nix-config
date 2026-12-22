{
  flake.modules.nixos.bazarr = {lib, ...}: {
    users.groups.media = lib.mkDefault {};

    services.bazarr = {
      enable = true;
      group = lib.mkDefault "media";
      openFirewall = lib.mkDefault false;
    };

    systemd.services.bazarr.serviceConfig.UMask = lib.mkForce "0002";
  };
}
