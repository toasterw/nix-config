{
  flake.modules.nixos.seerr = {lib, ...}: {
    users.groups.seerr.gid = lib.mkDefault 823;

    users.users.seerr = {
      uid = lib.mkDefault 823;
      isSystemUser = true;
      group = "seerr";
    };

    services.seerr = {
      enable = true;
      stateRevision = 1;
    };

    systemd.services.seerr = {
      environment.HOST = lib.mkDefault "127.0.0.1";
      serviceConfig = {
        DynamicUser = lib.mkForce false;
        User = "seerr";
        Group = "seerr";
        StateDirectoryMode = "0700";
      };
    };
  };
}
