{
  hosts.nixos.configuration = {
    pkgs,
    lib,
    config,
    ...
  }: let
    kp = config.boot.kernelPackages;
    hasZenpower = kp ? zenpower;
    hasIt87 = kp ? it87;
  in {
    networking.hostName = "nixos";
    system.stateVersion = "26.05";

    bootloader.secureBoot = true;

    boot.kernelPackages = pkgs.linuxPackages_latest;
    boot.kernelParams = [
      "acpi_enforce_resources=lax" # fix resource loading conflict with it87
    ];

    boot.blacklistedKernelModules = lib.optional hasZenpower "k10temp";
    boot.kernelModules =
      lib.optional hasZenpower "zenpower"
      ++ lib.optional hasIt87 "it87";
    boot.extraModulePackages =
      lib.optional hasZenpower kp.zenpower
      ++ lib.optional hasIt87 (
        kp.it87.overrideAttrs (old: {
          # Workaround: nixpkgs sets INSTALL_MOD_DIR=kernel/drivers/hwmon, which collides
          # with the in-tree it87.ko.xz when modules_install compresses the module.
          # Installing into updates/ avoids the collision and takes precedence in depmod.
          makeFlags =
            (lib.remove "INSTALL_MOD_DIR=kernel/drivers/hwmon" (old.makeFlags or []))
            ++ ["INSTALL_MOD_DIR=updates"];
        })
      );

    boot.extraModprobeConfig = lib.mkIf hasIt87 ''
      options it87 force_id=0x8696
    '';

    cachyos-eac = {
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

    hardware.wooting.enable = true;

    # Generic Razer Devices (Synapse Web)
    services.udev.extraRules = ''
      SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1532", MODE:="0660", GROUP="input", TAG+="uaccess"
      SUBSYSTEM=="usb", ATTRS{idVendor}=="1532", MODE:="0660", GROUP="input", TAG+="uaccess"
    '';

    environment.etc."libinput/local-overrides.quirks".text = ''
      [Glorious Model O Wireless]
      MatchName=Glorious Model O Wireless
      ModelBouncingKeys=1
    '';

    mangowm = {
      sourcedFiles = [./mango.conf];
      ddc.enable = true;
    };

    powerManagement.cpuFreqGovernor = "powersave";
  };
}
