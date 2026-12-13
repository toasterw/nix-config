{...}: {
  flake.nixosModules.docker = {
    lib,
    config,
    ...
  }: {
    virtualisation.docker = {
      enable = true;
      storageDriver = lib.mkDefault null;
      enableOnBoot = lib.mkDefault false;
      autoPrune.enable = lib.mkDefault true;
    };

    users.users.${config.user.name}.extraGroups = ["docker"];
  };
}
