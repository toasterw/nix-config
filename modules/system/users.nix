{
  flake.modules.nixos.users = {
    lib,
    config,
    ...
  }: {
    key = "flake.modules.nixos.users";

    options = {
      primaryUser = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Primary user account name for host-level paths such as nh.flake.";
      };

      users.users = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule ({config, ...}: {
            options.isAdmin = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Grant wheel and privileged feature groups (podman, libvirtd).";
            };

            config.extraGroups = lib.mkIf config.isAdmin ["wheel"];
          })
        );
      };
    };

    config.assertions = [
      {
        assertion = config.primaryUser == null || (config.users.users ? ${config.primaryUser});
        message = "primaryUser (${toString config.primaryUser}) must exist in users.users.";
      }
    ];
  };

  flake.modules.darwin.users = {lib, ...}: {
    key = "flake.modules.darwin.users";

    options.users.users = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule ({name, ...}: {
          config.home = lib.mkIf (name != "root" && !lib.hasPrefix "_" name) (lib.mkDefault "/Users/${name}");
        })
      );
    };
  };
}
