{
  flake.modules.nixos.radarr = {lib, ...}: {
    users.groups.media = lib.mkDefault {};

    services.radarr = {
      enable = true;
      group = lib.mkDefault "media";
      openFirewall = lib.mkDefault false;
    };

    systemd.services.radarr.serviceConfig.UMask = lib.mkForce "0002";
  };
}
