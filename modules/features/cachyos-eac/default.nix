{inputs, ...}: {
  flake.modules.nixos.cachyos-eac = {
    pkgs,
    lib,
    config,
    ...
  }: {
    imports = [inputs.cachyos-eac.nixosModules.default];

    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux;
        message = "cachyos-eac is only supported on x86_64-linux.";
      }
    ];

    cachyos-eac = {
      enable = true;
      nvidia.enable = lib.mkDefault (lib.elem "nvidia" config.services.xserver.videoDrivers);
    };
  };
}
