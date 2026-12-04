{inputs, ...}: {
  flake.nixosModules.cachyos-eac = {lib, ...}: {
    imports = [inputs.cachyos-eac.nixosModules.default];

    cachyos-eac = {
      enable = true;
      nvidia.enable = true;
      bootloader.removeKernelParams = ["acpi_enforce_resources=lax"];
      extraConfig = {
        boot.kernelModules = {
          zenpower = lib.mkForce false;
          it87 = lib.mkForce false;
        };
        boot.blacklistedKernelModules.k10temp = lib.mkForce false;
      };
    };
  };
}
