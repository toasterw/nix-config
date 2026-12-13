{inputs, ...}: {
  flake.nixosModules.cachyos-eac = {pkgs, ...}: {
    imports = [inputs.cachyos-eac.nixosModules.default];

    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux;
        message = "cachyos-eac is only supported on x86_64-linux.";
      }
    ];

    cachyos-eac.enable = true;
  };
}
