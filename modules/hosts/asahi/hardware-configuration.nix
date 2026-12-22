{
  flake.modules.nixos."hosts/asahi" = {
    lib,
    modulesPath,
    ...
  }: {
    imports = [
      (modulesPath + "/installer/scan/not-detected.nix")
    ];

    boot.initrd.availableKernelModules = ["sdhci_pci"];

    fileSystems."/" = {
      device = "/dev/disk/by-uuid/aded2c33-a8c4-4926-9c4e-148605c9a84b";
      fsType = "btrfs";
      options = ["subvol=root"];
    };

    fileSystems."/home" = {
      device = "/dev/disk/by-uuid/aded2c33-a8c4-4926-9c4e-148605c9a84b";
      fsType = "btrfs";
      options = ["subvol=home"];
    };

    fileSystems."/nix" = {
      device = "/dev/disk/by-uuid/aded2c33-a8c4-4926-9c4e-148605c9a84b";
      fsType = "btrfs";
      options = ["subvol=nix"];
    };

    fileSystems."/boot" = {
      device = "/dev/disk/by-uuid/4B88-1813";
      fsType = "vfat";
      options = ["fmask=0077" "dmask=0077"];
    };

    fileSystems."/swap" = {
      device = "/dev/disk/by-uuid/aded2c33-a8c4-4926-9c4e-148605c9a84b";
      fsType = "btrfs";
      options = ["subvol=swap"];
    };

    nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
  };
}
