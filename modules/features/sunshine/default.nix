{
  flake.nixosModules.sunshine = {
    lib,
    config,
    ...
  }: {
    services.sunshine = {
      enable = true;
      capSysAdmin = lib.mkDefault false;
      openFirewall = true;
    };

    users.users.${config.user.name}.extraGroups = [
      "uinput"
    ];

    # Enable access to DS5 for Sunshine emulation
    services.udev.extraRules = ''
      KERNEL=="uhid", SUBSYSTEM=="misc", GROUP="uinput", MODE="0660"
    '';
  };
}
