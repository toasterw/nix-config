{
  flake.modules.nixos.zfs = {
    lib,
    config,
    ...
  }: let
    cfg = config.zfs;
  in {
    key = "flake.modules.nixos.zfs";

    options.zfs = {
      hostId = lib.mkOption {
        type = lib.types.str;
        example = "deadbeef";
        description = "8-character hexadecimal host ID required by ZFS (generate with: head -c 4 /dev/urandom | od -A none -t x4 | tr -d ' ').";
      };

      poolName = lib.mkOption {
        type = lib.types.str;
        default = "tank";
        description = "Primary ZFS data pool name imported on boot.";
      };
    };

    config = {
      assertions = [
        {
          assertion = builtins.match "^[0-9a-fA-F]{8}$" cfg.hostId != null;
          message = "zfs.hostId must be an 8-character hexadecimal string (e.g. \"deadbeef\").";
        }
        {
          assertion = cfg.poolName != "";
          message = "zfs.poolName must be a non-empty pool name.";
        }
      ];

      boot.supportedFilesystems = ["zfs"];
      networking.hostId = cfg.hostId;

      boot.zfs = {
        extraPools = [cfg.poolName];
        requestEncryptionCredentials = lib.mkDefault true;
      };

      systemd.tmpfiles.rules = [
        "d /etc/zfs/keys 0700 root root -"
      ];

      services.zfs.autoScrub.enable = lib.mkDefault true;

      services.sanoid = {
        enable = lib.mkDefault true;
        interval = lib.mkDefault "hourly";
        templates = {
          standard = lib.mkDefault {
            hourly = 24;
            daily = 14;
            weekly = 4;
            monthly = 6;
            yearly = 0;
            autosnap = true;
            autoprune = true;
          };
          media = lib.mkDefault {
            hourly = 6;
            daily = 7;
            weekly = 4;
            monthly = 3;
            yearly = 0;
            autosnap = true;
            autoprune = true;
          };
          timemachine = lib.mkDefault {
            hourly = 0;
            daily = 0;
            weekly = 0;
            monthly = 0;
            yearly = 0;
            autosnap = false;
            autoprune = true;
          };
        };
      };

      services.smartd = {
        enable = lib.mkDefault true;
        autodetect = lib.mkDefault true;
        defaults.monitored = lib.mkDefault "-a -o on -S on -n standby,q -s (S/../.././02|L/../../7/04) -W 4,45,55";
      };
    };
  };
}
