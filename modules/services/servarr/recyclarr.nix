{
  flake.modules.nixos.recyclarr = {
    lib,
    config,
    ...
  }: {
    services.recyclarr = {
      enable = lib.mkDefault (config.services.recyclarr.configuration != {});
      schedule = lib.mkDefault "daily";
    };
  };
}
