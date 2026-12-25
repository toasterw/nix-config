{
  flake.modules.nixos."hosts/homelab" = {
    virtualisation.vmVariant = {
      config,
      lib,
      vars,
      ...
    }: let
      tmGroup = config.samba.timeMachine.group;
      atticOwner =
        if config.services.atticd.enable
        then "${config.services.atticd.user} ${config.services.atticd.group}"
        else "root root";
    in {
      virtualisation = {
        memorySize = 8192;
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

      # Disable GPU hardware acceleration inside the headless QEMU staging VM.
      hardware.graphics.enable = lib.mkForce false;

      # Disable WireGuard so systemd-networkd does not require a sops LoadCredential key,
      # and disable ProtonVPN inside the qBittorrent container (placeholder key is empty).
      wireguard-server.enable = lib.mkForce false;
      containers.qbittorrent.config.protonvpn.enable = lib.mkForce false;

      # Skip sops decryption in the staging VM (it lacks the bare-metal host age key)
      # and provide empty placeholder files below so services don't fail on missing paths.
      system.activationScripts.setupSecrets = lib.mkForce {
        deps = [];
        text = "";
      };
      system.activationScripts.setupSecretsForUsers = lib.mkForce {
        deps = [];
        text = "";
      };
      users.users.admin = {
        hashedPassword = lib.mkForce "!";
        hashedPasswordFile = lib.mkForce null;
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

      networking.nat.externalInterface = lib.mkForce "eth0";
      podman.externalInterface = lib.mkForce "eth0";
      pangolin.allowedInterfaces = lib.mkForce ["eth0"];
      wings.allowedInterfaces = lib.mkForce ["eth0"];
      pihole.allowedInterfaces = lib.mkForce [];
      samba.allowedInterfaces = lib.mkForce [];
      nfs-server.allowedInterfaces = lib.mkForce [];

      # Allow SSH connections forwarded through QEMU's 10.0.2.0/24 SLIRP gateway.
      openssh = {
        allowedSubnets = lib.mkAfter ["10.0.2.0/24"];
        allowedInterfaces = lib.mkForce [];
      };

      # Skip bare-metal ZFS pool import, SMART, and Sanoid inside the staging VM.
      boot.zfs = {
        extraPools = lib.mkForce [];
        requestEncryptionCredentials = lib.mkForce false;
      };
      services.sanoid.enable = lib.mkForce false;
      services.smartd.enable = lib.mkForce false;

      # Provide local stand-in directories for ZFS dataset mountpoints and placeholder sops files.
      systemd.tmpfiles.rules =
        [
          "d /run/secrets 0751 root root -"
          "d ${vars.zfsRoot} 0755 root root -"
          "d ${vars.mediaDir} 2775 admin media -"
          "d ${vars.mediaDir}/music 0775 admin media -"
          "d ${vars.mediaDir}/torrents 0775 admin media -"
          "d ${vars.storageDir} 2775 admin media -"
          "d ${vars.immichDir} 0700 immich immich -"
          "d ${vars.timeMachineDir} 0755 root ${tmGroup} -"
          "d ${vars.backupDir} 0750 root root -"
          "d ${vars.atticDir} 0750 ${atticOwner} -"
        ]
        ++ map (user: "d ${vars.timeMachineDir}/${user} 0700 ${user} ${tmGroup} -") config.samba.timeMachine.users
        ++ lib.unique (map (s: "d ${builtins.dirOf s.path} 0751 root root -") (builtins.attrValues config.sops.secrets))
        ++ map (
          s: let
            owner =
              if s.owner != null
              then s.owner
              else "root";
            group =
              if s.group != null
              then s.group
              else "root";
          in "f ${s.path} ${s.mode} ${owner} ${group} -"
        ) (builtins.attrValues config.sops.secrets);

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

      systemd.services.navidrome = lib.mkIf config.services.navidrome.enable {
        unitConfig = {
          RequiresMountsFor = lib.mkForce [];
          ConditionPathIsMountPoint = lib.mkForce "";
        };
      };

      systemd.services.samba-smbd = lib.mkIf config.services.samba.enable {
        unitConfig = {
          RequiresMountsFor = lib.mkForce [];
          ConditionPathIsMountPoint = lib.mkForce "";
        };
      };

      systemd.services.nfs-server = lib.mkIf config.services.nfs.server.enable {
        unitConfig = {
          RequiresMountsFor = lib.mkForce [];
          ConditionPathIsMountPoint = lib.mkForce "";
        };
      };
    };
  };
}
