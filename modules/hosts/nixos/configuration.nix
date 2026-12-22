{
  flake.modules.nixos."hosts/nixos" = {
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
    boot.kernelParams = lib.optional hasIt87 "acpi_enforce_resources=lax"; # fix resource loading conflict with it87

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

    sops = {
      defaultSopsFile = ../../../secrets/nixos.yaml;
      secrets."wings/token".restartUnits = ["wings.service"];
    };

    wings = {
      enable = true;
      openApiFirewall = true;
      settings = {
        debug = false;
        uuid = "adc7cac7-2722-423b-ab10-99c98d73c710";
        token_id = "tnigmkYx4xKzuC2U";
        token._secret = config.sops.secrets."wings/token".path;
        api = {
          host = "0.0.0.0";
          port = 8080;
          ssl.enabled = false;
          upload_limit = 100;
        };
        system = {
          data = "/mnt/games/wings/data";
          sftp.bind_port = 2022;
        };
        remote = "https://panel.toaster.nz";
      };
    };

    networking.firewall.allowedTCPPorts = [25565];
    networking.firewall.allowedUDPPorts = [24454];
  };
}
