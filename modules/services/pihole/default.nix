{config, ...}: let
  inherit (config.flake.modules.nixos) firewall;
in {
  flake.modules.nixos.pihole = {
    lib,
    config,
    ...
  }: let
    cfg = config.pihole;
    hasAllowedSubnets = cfg.allowedSubnets != [];
    rewriteLines = lib.mapAttrsToList (domain: ip: "address=/${domain}/${ip}") cfg.wildcardRewrites;
  in {
    key = "flake.modules.nixos.pihole";

    imports = [firewall];

    options.pihole = {
      enable =
        lib.mkEnableOption "Pi-hole FTL DNS server and web dashboard"
        // {
          default = true;
        };

      allowedSubnets = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        example = ["192.168.0.0/24" "192.168.2.0/24" "10.100.0.0/24"];
        description = "CIDR subnets allowed to query DNS on port 53 (TCP/UDP).";
      };

      webHostName = lib.mkOption {
        type = lib.types.str;
        default = "pi.hole";
        description = "Hostname for the Pi-hole web dashboard.";
      };

      webBindAddress = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1:8053";
        description = "Address:port for Pi-hole's built-in HTTP dashboard (intended for reverse proxying).";
      };

      upstreams = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "1.1.1.1"
          "9.9.9.9"
        ];
        description = "Upstream DNS servers.";
      };

      wildcardRewrites = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {};
        example = {"example.com" = "192.168.2.10";};
        description = "Map of domain -> IPv4 address for split-horizon wildcard DNS rewrites (resolves domain and *.domain to the given IP).";
      };

      disableWebPassword = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Disable Pi-hole web UI password (only use when proxied behind a LAN/VPN allowlist or SSO).";
      };

      lists = lib.mkOption {
        type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
        default = [
          {
            url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
            description = "StevenBlack unified hosts (adware + malware)";
          }
        ];
        description = "Blocklists/allowlists passed to services.pihole-ftl.lists.";
      };
    };

    config = lib.mkIf cfg.enable {
      services.pihole-ftl = {
        enable = true;
        openFirewallDNS = !hasAllowedSubnets;
        openFirewallDHCP = false;
        openFirewallWebserver = false;
        lists = cfg.lists;
        queryLogDeleter = {
          enable = lib.mkDefault true;
          age = lib.mkDefault 30;
        };
        settings = {
          dns = {
            upstreams = cfg.upstreams;
            listeningMode = lib.mkDefault "ALL";
            dnssec = lib.mkDefault true;
            domainNeeded = lib.mkDefault true;
            bogusPriv = lib.mkDefault true;
          };
          misc.dnsmasq_lines = rewriteLines;
          webserver.api = lib.mkMerge [
            {cli_pw = true;}
            (lib.mkIf cfg.disableWebPassword {pwhash = "";})
          ];
        };
      };

      services.pihole-web = {
        enable = true;
        hostName = cfg.webHostName;
        ports = [cfg.webBindAddress];
      };

      services.resolved.settings.Resolve.DNSStubListener = false;
      environment.etc."resolv.conf".source =
        lib.mkIf config.services.resolved.enable (lib.mkForce "/run/systemd/resolve/resolv.conf");

      systemd.services.pihole-ftl.after = ["systemd-resolved.service"];

      firewall.subnetRules = lib.optional hasAllowedSubnets {
        subnets = cfg.allowedSubnets;
        tcpPorts = [53];
        udpPorts = [53];
      };
    };
  };
}
