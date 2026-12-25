{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    modulesPath,
    ...
  }: {
    imports = [
      (modulesPath + "/installer/scan/not-detected.nix")
    ];

    boot.initrd.availableKernelModules = ["nvme" "xhci_pci" "ahci" "usb_storage" "sd_mod"];
    boot.initrd.kernelModules = [];
    boot.kernelModules = ["kvm-amd"];
    boot.extraModulePackages = [];

    fileSystems."/" = {
      device = "zpool/root";
      fsType = "zfs";
      options = ["zfsutil"];
    };

    fileSystems."/nix" = {
      device = "nvme/nix";
      fsType = "zfs";
      neededForBoot = true;
    };

    fileSystems."/var" = {
      device = "zpool/var";
      fsType = "zfs";
      options = ["zfsutil"];
    };

    fileSystems."/home" = {
      device = "zpool/home";
      fsType = "zfs";
      options = ["zfsutil"];
    };

    fileSystems."/boot" = {
      device = "/dev/disk/by-uuid/69E2-E212";
      fsType = "vfat";
      options = ["fmask=0077" "dmask=0077"];
    };

    # NOTE: Switch device to /dev/disk/by-partuuid/... before enabling randomEncryption.enable = true
    # (randomEncryption wipes the swap filesystem UUID on every boot).
    swapDevices = [
      {device = "/dev/disk/by-uuid/c763540f-a7b0-4153-8dfd-4538d14bf1cb";}
    ];

    nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
    hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
  };
}
