{
  flake.modules.nixos.sonarr = {lib, ...}: {
    users.groups.media = lib.mkDefault {};

    services.sonarr = {
      enable = true;
      group = lib.mkDefault "media";
      openFirewall = lib.mkDefault false;
    };

    systemd.services.sonarr.serviceConfig = {
      UMask = lib.mkForce "0002";
      # Keep /var/lib/sonarr private so config.xml (API key) is not world/group-readable.
      StateDirectoryMode = "0700";
    };
  };
}
