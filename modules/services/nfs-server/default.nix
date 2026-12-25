{config, ...}: let
  inherit (config.flake.modules.nixos) firewall;
in {
  flake.modules.nixos.nfs-server = {
    lib,
    config,
    ...
  }: let
    cfg = config.nfs-server;

    clientSubmodule = lib.types.submodule {
      options = {
        host = lib.mkOption {
          type = lib.types.str;
          example = "192.168.1.10";
          description = "Client IPv4/IPv6 address or CIDR allowed to mount this export (used in /etc/exports and nftables input rules).";
        };

        options = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = ["rw" "sync" "no_subtree_check"];
          description = "NFS export options for this client.";
        };
      };
    };

    exportSubmodule = lib.types.submodule {
      options = {
        source = lib.mkOption {
          type = lib.types.str;
          example = "/srv/zfs/data";
          description = "Local source directory to bind-mount under exportRoot and export over NFSv4.2.";
        };

        clients = lib.mkOption {
          type = lib.types.listOf clientSubmodule;
          default = [];
          description = "Authorized NFS clients for this export.";
        };

        fsid = lib.mkOption {
          type = lib.types.nullOr lib.types.int;
          default = null;
          description = "Optional explicit numeric fsid appended to each client's export options.";
        };
      };
    };

    activeExports = lib.filterAttrs (_: exp: exp.clients != []) cfg.exports;
    allClients = lib.unique (lib.concatMap (exp: map (c: c.host) exp.clients) (lib.attrValues activeExports));
    hasClients = allClients != [];

    formatClient = c: extraOpts: "${c.host}(${lib.concatStringsSep "," (c.options ++ extraOpts)})";

    pseudoRootLine =
      "${cfg.exportRoot} "
      + lib.concatMapStringsSep " " (host: "${host}(ro,fsid=0,crossmnt,no_subtree_check)") allClients;

    exportLines =
      lib.mapAttrsToList (name: exp: let
        extraOpts = lib.optional (exp.fsid != null) "fsid=${toString exp.fsid}";
      in
        "${cfg.exportRoot}/${name} "
        + lib.concatMapStringsSep " " (c: formatClient c extraOpts) exp.clients)
      activeExports;
  in {
    key = "flake.modules.nixos.nfs-server";

    imports = [firewall];

    options.nfs-server = {
      enable =
        lib.mkEnableOption "NFSv4.2 server with bind-mounted exports and per-client nftables rules"
        // {
          default = true;
        };

      exportRoot = lib.mkOption {
        type = lib.types.str;
        default = "/export";
        description = "NFSv4 pseudo-root directory under which exports are bind-mounted (exported with fsid=0).";
      };

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Optional input interfaces scoping NFS nftables subnetRules via iifname.";
      };

      exports = lib.mkOption {
        type = lib.types.attrsOf exportSubmodule;
        default = {};
        example = {
          data = {
            source = "/srv/zfs/data";
            clients = [
              {host = "192.168.1.10";}
            ];
          };
        };
        description = "Map of export name (<exportRoot>/<name>) -> source path and authorized clients.";
      };
    };

    config = lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = cfg.exportRoot != "" && !lib.hasSuffix "/" cfg.exportRoot;
          message = "nfs-server.exportRoot must be a non-empty path without a trailing slash (got '${cfg.exportRoot}').";
        }
        {
          assertion = lib.all (exp: exp.source != "" && !lib.hasSuffix "/" exp.source) (lib.attrValues cfg.exports);
          message = "nfs-server.exports.<name>.source must be a non-empty path without a trailing slash.";
        }
      ];

      services.nfs = {
        settings.nfsd = {
          udp = false;
          tcp = true;
          vers3 = false;
          vers4 = true;
          "vers4.0" = false;
          "vers4.1" = false;
          "vers4.2" = true;
        };

        server = {
          enable = true;
          createMountPoints = false;
          exports = lib.mkIf hasClients (
            lib.concatStringsSep "\n" ([pseudoRootLine] ++ exportLines) + "\n"
          );
        };
      };

      systemd.tmpfiles.rules = [
        "d ${cfg.exportRoot} 0755 root root -"
      ];

      # Bind-mount sources into the NFSv4 pseudo-root only when each source is actually mounted,
      # preventing empty rootfs directories from being exported if the storage pool fails to mount.
      systemd.mounts =
        lib.mapAttrsToList (name: exp: {
          description = "NFSv4 bind mount for ${name}";
          what = exp.source;
          where = "${cfg.exportRoot}/${name}";
          type = "none";
          options = "bind";
          wantedBy = ["local-fs.target"];
          unitConfig = {
            RequiresMountsFor = [exp.source];
            ConditionPathIsMountPoint = exp.source;
          };
        })
        cfg.exports;

      firewall.subnetRules = lib.optional hasClients {
        interfaces = cfg.allowedInterfaces;
        subnets = allClients;
        tcpPorts = [2049];
      };

      systemd.services.nfs-server = {
        unitConfig = lib.mkIf (cfg.exports != {}) {
          RequiresMountsFor = map (name: "${cfg.exportRoot}/${name}") (lib.attrNames cfg.exports);
          ConditionPathIsMountPoint = map (exp: exp.source) (lib.attrValues cfg.exports);
        };
      };
    };
  };
}
