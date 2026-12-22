{
  flake.modules.nixos.sunshine = {lib, ...}: {
    options.users.users = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule ({config, ...}: {
          config.extraGroups = lib.mkIf config.isNormalUser ["uinput"];
        })
      );
    };

    config = {
      services.sunshine = {
        enable = true;
        openFirewall = lib.mkDefault true;
      };

      # Enable access to DS5 for Sunshine emulation
      services.udev.extraRules = ''
        KERNEL=="uhid", SUBSYSTEM=="misc", GROUP="uinput", MODE="0660"
      '';
    };
  };
}
