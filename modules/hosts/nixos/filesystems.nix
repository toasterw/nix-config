let
  nfsOptions = [
    "x-systemd.automount"
    "noauto"
    "nofail"
    "_netdev"
    "x-systemd.mount-timeout=15s"
    "x-systemd.idle-timeout=600"
    "hard"
    "timeo=150"
  ];
in {
  flake.modules.nixos."hosts/nixos" = {
    fileSystems = {
      "/mnt/games" = {
        device = "/dev/disk/by-uuid/ea01290c-b53c-d7ad-c379-393369f4464f";
        fsType = "btrfs";
        options = [
          "users"
          "nofail"
          "exec"
          "noatime"
          "compress=zstd"
        ];
      };
      "/mnt/media" = {
        device = "192.168.2.10:/media";
        fsType = "nfs4";
        options = nfsOptions;
      };
      "/mnt/storage" = {
        device = "192.168.2.10:/storage";
        fsType = "nfs4";
        options = nfsOptions;
      };
    };
  };
}
