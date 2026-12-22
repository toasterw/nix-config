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
    hasRoutes = cfg.localRoutes.routes != {};
    hasAllowList = cfg.localRoutes.allowedSubnets != [];
    hasLanOnly = lib.any (r: r.lanOnly) (lib.attrValues cfg.localRoutes.routes);
    enableLanMiddleware = hasLanOnly && hasAllowList;
    preferWildcard = pangolinCfg.settings.domains.domain1.prefer_wildcard_cert or false;
    wildcardDomains = [
      {
        main = pangolinCfg.baseDomain;
        sans = ["*.${pangolinCfg.baseDomain}"];
      }
    ];

    mkUrl = upstream:
      if lib.hasPrefix "http://" upstream || lib.hasPrefix "https://" upstream
      then upstream
      else "http://${upstream}";

    routeSubmodule = lib.types.submodule {
      options = {
        upstream = lib.mkOption {
          type = lib.types.str;
          example = "127.0.0.1:8096";
          description = "Backend address (host:port or full URL) to reverse proxy to.";
        };

        lanOnly = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Restrict this route to pangolin.localRoutes.allowedSubnets via Traefik ipAllowList.";
        };
      };
    };

    routeRouters =
      lib.concatMapAttrs (name: route: let
        hostRule = "Host(`${name}.${pangolinCfg.baseDomain}`)";
        lanMiddleware = lib.optional (route.lanOnly && enableLanMiddleware) "lan-only";
      in {
        "local-${name}-redirect" = {
          rule = hostRule;
          entryPoints = ["web"];
          middlewares = ["redirect-to-https"] ++ lanMiddleware;
          service = "local-${name}";
        };
        "local-${name}" = {
          rule = hostRule;
          entryPoints = ["websecure"];
          middlewares = lanMiddleware;
          service = "local-${name}";
          tls =
            {
              certResolver = "letsencrypt";
            }
            // lib.optionalAttrs preferWildcard {
              domains = wildcardDomains;
            };
        };
      })
      cfg.localRoutes.routes;

    routeServices =
      lib.mapAttrs' (name: route:
        lib.nameValuePair "local-${name}" {
          loadBalancer.servers = [
            {url = mkUrl route.upstream;}
          ];
        })
      cfg.localRoutes.routes;
  in {
    key = "flake.modules.nixos.pangolin";

    options.pangolin.localRoutes = {
      allowedSubnets = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        example = ["192.168.0.0/24" "192.168.2.0/24" "10.100.0.0/24"];
        description = "CIDR subnets allowed to access routes with lanOnly = true.";
      };

      routes = lib.mkOption {
        type = lib.types.attrsOf routeSubmodule;
        default = {};
        description = "Optional static Traefik routes (<name>.<baseDomain>) declared in Nix alongside Pangolin UI-managed routes.";
      };
    };

    config = lib.mkMerge [
      {
        services.pangolin = {
          enable = lib.mkDefault (pangolinCfg.environmentFile != null && pangolinCfg.baseDomain != null);
          openFirewall = lib.mkDefault true;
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

      (lib.mkIf (pangolinCfg.enable && hasRoutes) {
        services.traefik.dynamicConfigOptions.http = lib.mkMerge [
          {
            routers = routeRouters;
            services = routeServices;
          }
          (lib.mkIf enableLanMiddleware {
            middlewares.lan-only.ipAllowList.sourceRange = cfg.localRoutes.allowedSubnets;
          })
        ];
      })
    ];
  };
}
