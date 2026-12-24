{
  flake.modules.nixos."hosts/homelab" = {
    virtualisation.vmVariant = {
      config,
      lib,
      ...
    }: let
      tmGroup = config.samba.timeMachine.group;
      atticOwner =
        if config.services.atticd.enable
        then "${config.services.atticd.user} ${config.services.atticd.group}"
        else "root root";
    in {
      virtualisation = {
        memorySize = 4096;
        cores = 4;
        diskSize = 16384;
        graphics = false;
        forwardPorts = [
          {
            from = "host";
            host.address = "127.0.0.1";
            host.port = 2222;
            guest.port = 22;
          }
          {
            from = "host";
            host.address = "127.0.0.1";
            host.port = 8080;
            guest.port = 80;
          }
          {
            from = "host";
            host.address = "127.0.0.1";
            host.port = 8443;
            guest.port = 443;
          }
        ];
      };

      # Use QEMU user-mode DHCP instead of bare-metal static/VLAN networking.
      systemd.network.netdevs."10-lan-vlan".enable = lib.mkForce false;
      systemd.network.networks = {
        "05-lan-physical".enable = lib.mkForce false;
        "10-lan".enable = lib.mkForce false;
        "20-vm-dhcp" = {
          matchConfig.Name = "en* eth*";
          networkConfig.DHCP = "yes";
        };
      };

      # Allow SSH connections forwarded through QEMU's 10.0.2.0/24 SLIRP gateway.
      openssh.allowedSubnets = lib.mkAfter ["10.0.2.0/24"];

      # Skip bare-metal ZFS pool import, SMART, and Sanoid inside the staging VM.
      boot.zfs = {
        extraPools = lib.mkForce [];
        requestEncryptionCredentials = lib.mkForce false;
      };
      services.sanoid.enable = lib.mkForce false;
      services.smartd.enable = lib.mkForce false;

      # Provide local stand-in directories for ZFS dataset mountpoints.
      systemd.tmpfiles.rules = [
        "d /mnt/NAS 0755 root root -"
        "d /mnt/NAS/media 0775 root media -"
        "d /mnt/NAS/media/music 0775 root media -"
        "d /mnt/NAS/media/torrents 0775 root media -"
        "d /mnt/NAS/storage 0775 root media -"
        "d /mnt/NAS/immich 0700 immich immich -"
        "d /mnt/NAS/timemachine 0755 root ${tmGroup} -"
        "d /mnt/NAS/timemachine/tmuser2 0700 tmuser2 ${tmGroup} -"
        "d /mnt/NAS/timemachine/macbook 0700 macbook ${tmGroup} -"
        "d /mnt/NAS/timemachine/tmuser1 0700 tmuser1 ${tmGroup} -"
        "d /mnt/NAS/backup 0750 root root -"
        "d /mnt/NAS/attic 0750 ${atticOwner} -"
      ];

      # Clear mountpoint guards so services start against the stand-in directories.
      systemd.services."container@qbittorrent" = {
        requires = lib.mkForce [];
        after = lib.mkForce ["network-online.target"];
        unitConfig = {
          RequiresMountsFor = lib.mkForce [];
          ConditionPathIsMountPoint = lib.mkForce "";
        };
      };

      systemd.services.atticd = lib.mkIf config.services.atticd.enable {
        unitConfig = {
          RequiresMountsFor = lib.mkForce [];
          ConditionPathIsMountPoint = lib.mkForce "";
        };
      };
    };
  };
}
