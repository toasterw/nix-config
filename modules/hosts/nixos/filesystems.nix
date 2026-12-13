let
  nfsOptions = [
    "x-systemd.automount"
    "noauto"
    "_netdev"
    "x-systemd.mount-timeout=15"
    "x-systemd.idle-timeout=600"
    "soft"
    "timeo=150"
  ];
in {
  hosts.nixos.filesystems = {
    storage.btrfs.extraScrubFileSystems = ["/mnt/games"];

    fileSystems = {
      "/mnt/games".options = [
        "users"
        "nofail"
        "exec"
        "noatime"
        "compress=zstd"
      ];
      "/mnt/Jellyfin".options = nfsOptions;
      "/mnt/NAS".options = nfsOptions;
    };
  };
}
