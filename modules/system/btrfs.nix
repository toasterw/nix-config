{...}: {
  flake.nixosModules.btrfs = {
    pkgs,
    lib,
    config,
    ...
  }: {
    options.storage = {
      btrfs.extraScrubFileSystems = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Additional Btrfs mount points to include in periodic auto-scrubbing.";
      };

      swap.sizeMiB = lib.mkOption {
        type = lib.types.int;
        default = 16384;
        description = "Size of the encrypted swapfile in MiB.";
      };
    };

    config = {
      environment.systemPackages = [
        pkgs.compsize
      ];

      fileSystems = {
        "/".options = [
          "compress=zstd"
          "noatime"
        ];
        "/home".options = [
          "compress=zstd"
          "noatime"
        ];
        "/nix".options = [
          "compress=zstd"
          "noatime"
        ];
        "/swap".options = ["noatime"];
      };

      services.btrfs.autoScrub = {
        enable = true;
        interval = "monthly";
        fileSystems = ["/"] ++ config.storage.btrfs.extraScrubFileSystems;
      };

      boot.zswap = {
        enable = true;
        maxPoolPercent = 25;
        shrinkerEnabled = true;
        compressor = lib.mkDefault "lz4";
        acceptThresholdPercent = 90;
      };

      swapDevices = [
        {
          device = "/swap/swapfile";
          options = ["discard"];
          size = config.storage.swap.sizeMiB;
          randomEncryption = {
            enable = true;
            allowDiscards = true;
          };
        }
      ];
    };
  };
}
