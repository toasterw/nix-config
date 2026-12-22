{inputs, ...}: {
  flake.modules.nixos.epic-games-launcher = {
    pkgs,
    lib,
    config,
    ...
  }: let
    hasNvidia = lib.elem "nvidia" config.services.xserver.videoDrivers;
  in {
    environment.systemPackages = lib.optionals (pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux) [
      (inputs.wrappers.lib.wrapPackage {
        inherit pkgs;
        package = pkgs.epic-games-launcher;
        # Prevent Fortnite crashing on Nvidia (EGL lacks per-game env vars).
        env = lib.optionalAttrs hasNvidia {
          VKD3D_DISABLE_EXTENSIONS = "VK_NV_raw_access_chains";
        };
      })
    ];
  };
}
