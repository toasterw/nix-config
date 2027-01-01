{config, ...}: let
  inherit (config.flake.modules.nixos) firewall;
in {
  flake.modules.nixos.samba = {
    lib,
    config,
    ...
  }: let
    cfg = config.samba;
    tm = cfg.timeMachine;
    hasAllowedSubnets = cfg.allowedSubnets != [];
    requiredMounts =
      lib.optionals tm.enable (
        [tm.path]
        ++ map (u: "${tm.path}/${u}") tm.users
      )
      ++ map (s: s.path) (lib.filter (s: s ? path) (lib.attrValues cfg.shares));

    avahiSmbServiceXml = lib.concatStringsSep "\n" (
      [
        "<?xml version=\"1.0\" standalone='no'?><!--*-nxml-*-->"
        "<!DOCTYPE service-group SYSTEM \"avahi-service.dtd\">"
        "<service-group>"
        "  <name replace-wildcards=\"yes\">%h</name>"
        "  <service>"
        "    <type>_smb._tcp</type>"
        "    <port>445</port>"
        "  </service>"
        "  <service>"
        "    <type>_device-info._tcp</type>"
        "    <port>0</port>"
        "    <txt-record>model=${
          if tm.enable
          then "TimeCapsule8,119"
          else "MacSamba"
        }</txt-record>"
        "  </service>"
      ]
      ++ lib.optionals tm.enable [
        "  <service>"
        "    <type>_adisk._tcp</type>"
        "    <port>9</port>"
        "    <txt-record>sys=waMa=0,adVF=0x100</txt-record>"
        "    <txt-record>dk0=adVN=${lib.escapeXML tm.shareName},adVF=0x82</txt-record>"
        "  </service>"
      ]
      ++ [
        "</service-group>"
        ""
      ]
    );
  in {
    key = "flake.modules.nixos.samba";

    imports = [firewall];

    options.samba = {
      enable =
        lib.mkEnableOption "Samba SMB3 server with macOS fruit support and Avahi discovery"
        // {
          default = true;
        };

      allowedSubnets = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        example = ["192.168.0.0/24" "192.168.1.0/24" "10.100.0.0/24"];
        description = "IPv4/IPv6 addresses or CIDRs allowed to reach SMB (TCP 445) and mDNS (UDP 5353) via nftables.";
      };

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Optional input interfaces scoping Samba nftables subnetRules via iifname and Avahi allow-interfaces.";
      };

      shares = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
        default = {};
        example = {
          files = {
            path = "/srv/zfs/files";
            "valid users" = "toaster";
            writable = "yes";
            "force group" = "media";
            "create mask" = "0664";
            "directory mask" = "0775";
          };
        };
        description = "Additional Samba share sections merged into services.samba.settings.";
      };

      timeMachine = {
        enable = lib.mkEnableOption "macOS Time Machine SMB share and Avahi _adisk._tcp advertisement";

        shareName = lib.mkOption {
          type = lib.types.str;
          default = "timemachine";
          description = "SMB share name advertised for Time Machine backups.";
        };

        path = lib.mkOption {
          type = lib.types.str;
          default = "/mnt/NAS/timemachine";
          description = "Base filesystem path backing per-user Time Machine directories (<path>/%U).";
        };

        users = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = ["timemachine"];
          example = ["alice" "bob"];
          description = "Dedicated UNIX/Samba users owning per-user Time Machine subdirectories (<path>/%U).";
        };

        group = lib.mkOption {
          type = lib.types.str;
          default = "timemachine";
          description = "Dedicated UNIX group for the Time Machine user and directory.";
        };

        maxSize = lib.mkOption {
          type = lib.types.str;
          default = "2T";
          description = "Maximum reported Time Machine capacity (fruit:time machine max size).";
        };
      };
    };

    config = lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = !(cfg.shares ? global);
          message = "samba.shares must not contain a 'global' section; configure global options via services.samba.settings.global.";
        }
        {
          assertion = !(tm.enable && (cfg.shares ? ${tm.shareName}));
          message = "samba.shares cannot define '${tm.shareName}' while samba.timeMachine is enabled with the same shareName.";
        }
        {
          assertion = tm.enable -> tm.users != [];
          message = "samba.timeMachine.users must not be empty when samba.timeMachine.enable is true.";
        }
      ];

      services.samba = {
        enable = true;
        openFirewall = lib.mkForce false;
        smbd.enable = true;
        nmbd.enable = false;
        winbindd.enable = false;

        settings = lib.mkMerge [
          {
            global = {
              workgroup = lib.mkDefault "WORKGROUP";
              "server string" = lib.mkDefault "%h";
              security = "user";
              "map to guest" = "never";
              "server min protocol" = "SMB3_00";
              "smb encrypt" = "required";
              "disable netbios" = "yes";
              "smb ports" = "445";

              # Disable legacy printer sharing
              "load printers" = "no";
              printing = "bsd";
              "printcap name" = "/dev/null";
              "disable spoolss" = "yes";
              "show add printer wizard" = "no";

              # macOS / Apple SMB2+ extensions
              "vfs objects" = "fruit streams_xattr";
              "fruit:aapl" = "yes";
              "fruit:metadata" = "stream";
              "fruit:model" = lib.mkDefault (
                if tm.enable
                then "TimeCapsule8,119"
                else "MacSamba"
              );
              "fruit:posix_rename" = "yes";
              "fruit:veto_appledouble" = "no";
              "fruit:nfs_aces" = "no";
              "fruit:wipe_intentionally_left_blank_rfork" = "yes";
              "fruit:delete_empty_adfiles" = "yes";
            };
          }
          cfg.shares
          (lib.mkIf tm.enable {
            ${tm.shareName} = {
              path = "${tm.path}/%U";
              "valid users" = tm.users;
              writable = "yes";
              browseable = "yes";
              public = "no";
              "vfs objects" = "fruit streams_xattr";
              "fruit:time machine" = "yes";
              "fruit:time machine max size" = tm.maxSize;
              "create mask" = "0600";
              "directory mask" = "0700";
            };
          })
        ];
      };

      users.groups = lib.mkIf tm.enable {
        ${tm.group} = {};
      };

      users.users = lib.mkIf tm.enable (
        lib.genAttrs tm.users (u: {
          description = "Time Machine SMB backup user (${u})";
          isSystemUser = true;
          inherit (tm) group;
          home = "/var/empty";
        })
      );

      # Use `z` (not `d`) so systemd-tmpfiles adjusts ownership/mode once the ZFS dataset is mounted
      # without creating a shadow directory on the root filesystem before the pool exists.
      systemd.tmpfiles.rules = lib.mkIf tm.enable (
        ["z ${tm.path} 0755 root ${tm.group} -"]
        ++ map (u: "z ${tm.path}/${u} 0700 ${u} ${tm.group} -") tm.users
      );

      services.avahi = {
        enable = true;
        nssmdns4 = false;
        openFirewall = lib.mkForce false;
        settings = {
          server.allow-interfaces = lib.mkIf (cfg.allowedInterfaces != []) cfg.allowedInterfaces;
          publish = {
            disable-publishing = false;
            disable-user-service-publishing = true;
            publish-addresses = true;
          };
        };
        extraServiceFiles.smb = avahiSmbServiceXml;
      };

      firewall.subnetRules = lib.optional hasAllowedSubnets {
        interfaces = cfg.allowedInterfaces;
        subnets = cfg.allowedSubnets;
        tcpPorts = [445];
        udpPorts = [5353];
      };

      systemd.services.samba-smbd = {
        unitConfig = {
          RequiresMountsFor = lib.mkIf (requiredMounts != []) requiredMounts;
          ConditionPathIsMountPoint = lib.mkIf (tm.enable && lib.hasPrefix "/mnt/" tm.path) tm.path;
        };
      };
    };
  };
}
