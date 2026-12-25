{
  flake.modules.nixos.btrfs = {
    pkgs,
    lib,
    config,
    ...
  }: {
    key = "flake.modules.nixos.btrfs";

    options = {
      btrfs.swapSizeMiB = lib.mkOption {
        type = lib.types.int;
        default = 16384;
        description = "Size of the encrypted swapfile in MiB.";
      };

      # Attach default Btrfs mount options only to mountpoints that the host actually defines
      # (checking `config.fileSystems ? ...` inside `config.fileSystems` would infinite-recurse).
      fileSystems = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule ({
            name,
            config,
            ...
          }: {
            config.options = lib.mkMerge [
              (lib.mkIf (config.fsType == "btrfs" && lib.elem name ["/" "/home" "/nix"]) [
                "compress=zstd"
                "noatime"
              ])
              (lib.mkIf (config.fsType == "btrfs" && name == "/swap") [
                "noatime"
              ])
            ];
          })
        );
      };
    };

    config = {
      assertions = [
        {
          assertion = config.fileSystems ? "/swap";
          message = "btrfs module requires a /swap mountpoint in fileSystems for /swap/swapfile.";
        }
      ];

      environment.systemPackages = [
        pkgs.compsize
      ];

      services.btrfs.autoScrub.enable = true;

      boot.zswap = {
        enable = true;
        compressor = lib.mkDefault "lz4";
      };

      swapDevices = [
        {
          device = "/swap/swapfile";
          options = ["discard"];
          size = config.btrfs.swapSizeMiB;
          randomEncryption = {
            enable = true;
            allowDiscards = true;
          };
        }
      ];
    };
  };
}
