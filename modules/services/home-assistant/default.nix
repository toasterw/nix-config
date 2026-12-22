{
  flake.modules.nixos.home-assistant = {
    lib,
    config,
    ...
  }: let
    configDir = config.services.home-assistant.configDir;
  in {
    services.home-assistant = {
      enable = true;
      openFirewallForComponents = lib.mkDefault true;
      extraComponents = lib.mkDefault [
        "default_config"
        "met"
        "radio_browser"
        "esphome"
        "isal"
      ];
      config = {
        default_config = {};
        http = {
          server_host = lib.mkDefault ["127.0.0.1" "::1"];
          server_port = lib.mkDefault 8123;
          use_x_forwarded_for = lib.mkDefault true;
          trusted_proxies = lib.mkDefault ["127.0.0.1" "::1"];
        };
        "automation ui" = "!include automations.yaml";
        "script ui" = "!include scripts.yaml";
        "scene ui" = "!include scenes.yaml";
      };
    };

    # Upstream home-assistant enables hardware.bluetooth at priority 100 whenever
    # default_config/esphome are listed; override at 90 so headless servers stay
    # clean while still allowing a host to `lib.mkForce true` if BT is present.
    hardware.bluetooth.enable = lib.mkOverride 90 false;

    # Allow mDNS/Zeroconf LAN device discovery for Home Assistant integrations.
    networking.firewall.allowedUDPPorts = [5353];

    # Ensure included UI files exist so Home Assistant starts cleanly on first boot.
    systemd.tmpfiles.rules = [
      "f ${configDir}/automations.yaml 0640 hass hass -"
      "f ${configDir}/scripts.yaml 0640 hass hass -"
      "f ${configDir}/scenes.yaml 0640 hass hass -"
    ];
  };
}
