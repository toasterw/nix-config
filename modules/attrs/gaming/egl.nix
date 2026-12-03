{inputs, ...}: {
  perSystem = {pkgs, ...}: {
    packages.epic-games-launcher = inputs.wrappers.lib.wrapPackage {
      inherit pkgs;
      package = pkgs.epic-games-launcher;
      # Prevent Fortnite crashing on Nvidia (EGL lacks per-game env vars).
      env.VKD3D_DISABLE_EXTENSIONS = "VK_NV_raw_access_chains";
    };
  };
}
