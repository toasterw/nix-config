{
  flake.modules.nixos.virtualisation = {
    pkgs,
    lib,
    ...
  }: {
    options.users.users = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule ({config, ...}: {
          config.extraGroups = lib.mkIf (config.isAdmin or false) ["libvirtd"];
        })
      );
    };

    config = {
      virtualisation.libvirtd = {
        enable = true;
        qemu.vhostUserPackages = [
          pkgs.virtiofsd
        ];
      };

      programs.virt-manager.enable = true;
    };
  };
}
