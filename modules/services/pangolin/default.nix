{
  flake.modules.nixos.pangolin = {
    lib,
    config,
    ...
  }: let
    cfg = config.pangolin;
    pangolinCfg = config.services.pangolin;
    hasRoutes = cfg.localRoutes.routes != {};
    hasAllowList = cfg.localRoutes.allowedSubnets != [];
    hasLanOnly = lib.any (r: r.lanOnly) (lib.attrValues cfg.localRoutes.routes);
    enableLanMiddleware = hasLanOnly && hasAllowList;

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
          tls.certResolver = "letsencrypt";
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
