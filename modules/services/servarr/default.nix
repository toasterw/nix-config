{config, ...}: {
  flake.modules.nixos.servarr = {
    imports = with config.flake.modules.nixos; [
      sonarr
      radarr
      prowlarr
      bazarr
      recyclarr
      flaresolverr
    ];
  };
}
