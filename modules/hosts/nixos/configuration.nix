{
  flake.nixosModules.nixos-configuration = {
    pkgs,
    lib,
    config,
    ...
  }: {
    user.name = "toaster";
    bootloader.secureBoot = true;

    boot.kernelPackages = pkgs.linuxPackages_latest;
    boot.kernelParams = [
      "acpi_enforce_resources=lax" # fix resource loading conflict with it87
      "drm.edid_firmware=DP-2:edid/virtual-display.bin"
      "video=DP-2:e"
    ];

    boot.blacklistedKernelModules = ["k10temp"];
    boot.kernelModules = [
      "zenpower"
      "it87"
    ];
    boot.extraModulePackages = let
      kp = config.boot.kernelPackages;
    in
      lib.optional (kp ? zenpower) kp.zenpower
      ++ lib.optional (kp ? it87) (
        kp.it87.overrideAttrs (old: {
          # Workaround: nixpkgs sets INSTALL_MOD_DIR=kernel/drivers/hwmon, which collides
          # with the in-tree it87.ko.xz when modules_install compresses the module.
          # Installing into updates/ avoids the collision and takes precedence in depmod.
          makeFlags =
            (lib.remove "INSTALL_MOD_DIR=kernel/drivers/hwmon" (old.makeFlags or []))
            ++ ["INSTALL_MOD_DIR=updates"];
        })
      );

    boot.extraModprobeConfig = ''
      options it87 force_id=0x8696
    '';

    hardware.firmware = [
      (pkgs.runCommand "virtual-display.bin" {} ''
        mkdir -p $out/lib/firmware/edid
        cp ${./virtual-display.bin} $out/lib/firmware/edid/virtual-display.bin
      '')
    ];

    hardware.wooting.enable = true;

    # Generic Razer Devices (Synapse Web)
    services.udev.extraRules = ''
      SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1532", MODE:="0660", GROUP="input" TAG+="uaccess"
      SUBSYSTEM=="usb", ATTRS{idVendor}=="1532", MODE:="0660", GROUP="input", TAG+="uaccess"
    '';

    environment.etc."libinput/local-overrides.quirks".text = lib.mkForce ''
      [Glorious Model O Wireless]
      MatchName=Glorious Model O Wireless
      ModelBouncingKeys=1
    '';

    powerManagement.cpuFreqGovernor = "performance";
  };
}
