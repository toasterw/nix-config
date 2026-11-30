{...}: {
  flake.nixosModules.docker = {...}: {
    virtualisation.docker = {
      enable = true;
      storageDriver = "btrfs";
      daemon = {
        settings.features.cdi = true;
      };
    };
  };
}
