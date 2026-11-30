{
  flake.nixosModules.sunshine = {...}: {
    services.sunshine = {
      enable = true;
      autoStart = true;
      capSysAdmin = true;
      openFirewall = true;
    };

    # Enable access to DS5 for Sunshine emulation
    services.udev.extraRules = ''
      KERNEL=="uhid", SUBSYSTEM=="misc", GROUP="uinput", MODE="0660"
    '';
  };
}
