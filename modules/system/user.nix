{...}: {
  flake.nixosModules.user = {
    lib,
    config,
    ...
  }: {
    options.user = {
      name = lib.mkOption {
        type = lib.types.str;
        default = "toaster";
        description = "Primary user account name.";
      };

      flakePath = lib.mkOption {
        type = lib.types.str;
        default = "${config.users.users.${config.user.name}.home}/nix-config";
        description = "Path to the NixOS flake configuration directory.";
      };
    };

    config.users.users.${config.user.name} = {
      isNormalUser = true;
      extraGroups = [
        "networkmanager"
        "wheel"
      ];
    };
  };
}
