{config, ...}: let
  inherit (config.flake.modules.nixos) firewall;
in {
  flake.modules.nixos.pihole = {
    lib,
    config,
    ...
  }: let
    cfg = config.pihole;
    ftlUser = config.services.pihole-ftl.user;
    piholeUid = config.users.users.${ftlUser}.uid;
    hasAllowedSubnets = cfg.allowedSubnets != [];
    rewriteLines = lib.concatLists (
      lib.mapAttrsToList (
        domain: ips:
          map (ip: "address=/${domain}/${ip}") (lib.toList ips)
      )
      cfg.wildcardRewrites
    );

    parseWebPort = portSpec:
      lib.pipe portSpec [
        (lib.splitString ":")
        lib.last
        (builtins.split "[[:alpha:]]+")
        builtins.head
        lib.toInt
      ];

    webPorts = lib.unique (
      lib.optionals (config.services.pihole-web.enable && config.services.pihole-web.ports != "") (
        map parseWebPort (lib.splitString "," config.services.pihole-web.ports)
      )
    );

    formatSet = vals:
      if builtins.length vals == 1
      then toString (builtins.head vals)
      else "{ ${lib.concatMapStringsSep ", " toString vals} }";

    hasWebGuard = cfg.webAllowedUids != [] && webPorts != [];
    allowedWebUids = lib.unique ([0] ++ lib.optional (piholeUid != null) piholeUid ++ cfg.webAllowedUids);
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

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Optional input interfaces scoping Pi-hole DNS nftables subnetRules via iifname.";
      };

      wildcardRewrites = lib.mkOption {
        type = lib.types.attrsOf (lib.types.either lib.types.str (lib.types.listOf lib.types.str));
        default = {};
        example = {"example.com" = ["192.168.2.10" "fd53:96e2:5169:3::10"];};
        description = "Map of domain -> IP address (or list of IPv4/IPv6 addresses) for split-horizon wildcard DNS rewrites.";
      };

      disableWebPassword = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Disable Pi-hole web UI password (only use when proxied behind a LAN/VPN allowlist or SSO).";
      };

      webAllowedUids = lib.mkOption {
        type = lib.types.listOf lib.types.ints.unsigned;
        default = [];
        description = "Additional numeric UIDs (besides root and the Pi-hole user) permitted to connect to Pi-hole's local web UI over loopback via nftables meta skuid.";
      };
    };

    config = lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = hasWebGuard -> config.networking.nftables.enable;
          message = "pihole.webAllowedUids requires networking.nftables.enable = true.";
        }
        {
          assertion = hasWebGuard -> piholeUid != null;
          message = "pihole.webAllowedUids requires a pinned static numeric UID on users.users.${ftlUser}.uid.";
        }
      ];

      # Pin a static numeric UID so pihole-ftl-setup / pihole CLI work under nftables meta skuid rules.
      users.users.${ftlUser}.uid = lib.mkDefault 824;

      services.pihole-ftl = {
        enable = true;
        openFirewallDNS = !hasAllowedSubnets;
        openFirewallDHCP = false;
        openFirewallWebserver = false;
        lists = lib.mkDefault [
          {
            url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
            description = "StevenBlack unified hosts (adware + malware)";
          }
        ];
        queryLogDeleter = {
          enable = lib.mkDefault true;
          age = lib.mkDefault 30;
        };
        settings = {
          dns = {
            upstreams = lib.mkDefault [
              "1.1.1.1"
              "9.9.9.9"
              "2606:4700:4700::1111"
              "2620:fe::fe"
            ];
            listeningMode = lib.mkDefault "ALL";
            dnssec = lib.mkDefault true;
            domainNeeded = lib.mkDefault true;
            bogusPriv = lib.mkDefault true;
          };
          misc.dnsmasq_lines = ["no-hosts"] ++ rewriteLines;
          webserver.api = lib.mkMerge [
            {cli_pw = true;}
            (lib.mkIf cfg.disableWebPassword {pwhash = "";})
          ];
        };
      };

      services.pihole-web = {
        enable = true;
        hostName = lib.mkDefault "pi.hole";
        ports = lib.mkDefault ["127.0.0.1:8053"];
      };

      services.resolved.settings.Resolve.DNSStubListener = false;
      environment.etc."resolv.conf".source =
        lib.mkIf config.services.resolved.enable (lib.mkForce "/run/systemd/resolve/resolv.conf");

      systemd.services.pihole-ftl.after = ["systemd-resolved.service"];

      firewall.subnetRules = lib.optional hasAllowedSubnets {
        interfaces = cfg.allowedInterfaces;
        subnets = cfg.allowedSubnets;
        tcpPorts = [53];
        udpPorts = [53];
      };

      networking.nftables.tables.pihole-web-guard = lib.mkIf hasWebGuard {
        family = "inet";
        content = ''
          chain output {
            type filter hook output priority filter; policy accept;
            oifname "lo" ip daddr 127.0.0.1 tcp dport ${formatSet webPorts} ct state new meta skuid != ${formatSet allowedWebUids} reject with tcp reset
            oifname "lo" ip6 daddr ::1 tcp dport ${formatSet webPorts} ct state new meta skuid != ${formatSet allowedWebUids} reject with tcp reset
          }
        '';
      };
    };
  };
}
