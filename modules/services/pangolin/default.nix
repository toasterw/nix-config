{inputs, ...}: {
  flake.modules.nixos.pangolin = {
    lib,
    pkgs,
    config,
    ...
  }: let
    cfg = config.pangolin;
    pangolinCfg = config.services.pangolin;
    traefikCfg = config.services.traefik;
    traefikDataDir = traefikCfg.dataDir;
    badgerSrc = inputs.badger-src;
    installBadger = pkgs.writeShellApplication {
      name = "traefik-install-badger";
      runtimeInputs = [pkgs.coreutils];
      text = ''
        rm -rf '${traefikDataDir}/plugins-local'
        mkdir -p '${traefikDataDir}/plugins-local/src/github.com/fosrl/badger'
        cp -r '${badgerSrc}/.' '${traefikDataDir}/plugins-local/src/github.com/fosrl/badger/'
        chown -R traefik:'${traefikCfg.group}' '${traefikDataDir}/plugins-local'
        chmod -R u+rwX,g+rX,o-rwx '${traefikDataDir}/plugins-local'
      '';
    };
    preferWildcard = pangolinCfg.settings.domains.domain1.prefer_wildcard_cert or false;
    wildcardDomains = [
      {
        main = pangolinCfg.baseDomain;
        sans = ["*.${pangolinCfg.baseDomain}"];
      }
    ];
    uniqueIfaces = lib.unique cfg.allowedInterfaces;
    hasScopedIfaces = uniqueIfaces != [];
    iifPrefix =
      if builtins.length uniqueIfaces == 1
      then ''iifname "${builtins.head uniqueIfaces}" ''
      else "iifname { ${lib.concatMapStringsSep ", " (i: ''"${i}"'') uniqueIfaces} } ";
  in {
    key = "flake.modules.nixos.pangolin";

    options.pangolin = {
      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Optional input interfaces scoping Pangolin/Traefik/Gerbil firewall ports (80/tcp, 443/tcp, 21820/udp, 51820/udp) instead of opening them on every interface.";
      };
    };

    config = lib.mkMerge [
      {
        services.pangolin = {
          enable = lib.mkDefault (pangolinCfg.environmentFile != null && pangolinCfg.baseDomain != null);
          openFirewall = lib.mkDefault (!hasScopedIfaces);
          # Shift off 3000-3003 so integration_port does not collide with Immich ML on 127.0.0.1:3003.
          settings.server = {
            external_port = lib.mkDefault 3010;
            internal_port = lib.mkDefault 3011;
            next_port = lib.mkDefault 3012;
            integration_port = lib.mkDefault 3013;
          };
        };

        services.gerbil.port = lib.mkDefault 3014;
      }

      (lib.mkIf pangolinCfg.enable {
        assertions = [
          {
            assertion = hasScopedIfaces -> config.networking.nftables.enable;
            message = "pangolin.allowedInterfaces requires networking.nftables.enable = true.";
          }
        ];

        # Pin a static numeric UID so nftables `meta skuid` guards validate in the Nix build sandbox.
        users.users.traefik.uid = lib.mkDefault 825;

        networking.firewall.extraInputRules = lib.mkIf hasScopedIfaces ''
          ${iifPrefix}tcp dport { 80, 443 } accept
          ${iifPrefix}udp dport { 21820, 51820 } accept
        '';

        # Load fosrl/badger locally from the Nix store instead of phoning home to plugins.traefik.io on every start.
        services.traefik.staticConfigOptions.experimental = lib.mkForce {
          localPlugins.badger.moduleName = "github.com/fosrl/badger";
        };

        # Run privileged (+) so we can clean up any stale root-owned plugins-local dir and chown for traefik.
        systemd.services.traefik.serviceConfig.ExecStartPre = lib.mkBefore [
          "+${lib.getExe installBadger}"
        ];
      })

      (lib.mkIf (pangolinCfg.enable && preferWildcard) {
        services.traefik = {
          # Query public DNS for DNS-01 propagation checks so split-horizon LAN DNS doesn't interfere.
          staticConfigOptions.certificatesResolvers.letsencrypt.acme.dnsChallenge.resolvers =
            lib.mkDefault ["1.1.1.1:53" "9.9.9.9:53"];
          # Work around upstream nixpkgs pangolin.nix passing `sans` as a string in a separate attrset.
          dynamicConfigOptions.http.routers.next-router.tls.domains = lib.mkForce wildcardDomains;
        };
      })
    ];
  };
}
