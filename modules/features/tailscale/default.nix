{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.tailscale = {
    lib,
    config,
    ...
  }: {
    key = "flake.modules.nixos.tailscale";

    options.tailscale.trustInterface = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to add the Tailscale interface to networking.firewall.trustedInterfaces.";
    };

    config = {
      services.tailscale = {
        enable = true;
        openFirewall = lib.mkDefault true;
        useRoutingFeatures = lib.mkDefault "client";
      };

      networking.firewall.trustedInterfaces = lib.mkIf config.tailscale.trustInterface [
        config.services.tailscale.interfaceName
      ];

      systemd.services.tailscaled.serviceConfig.Environment = lib.mkIf config.networking.nftables.enable [
        "TS_DEBUG_FIREWALL_MODE=nftables"
      ];
    };
  };

  flake.modules.darwin.tailscale = {
    imports = [
      flakeConfig.flake.modules.darwin.homebrew
    ];

    homebrew.casks = [
      "tailscale-app"
    ];

    darwin.disableSparkleUpdates = [
      "io.tailscale.ipn.macsys"
    ];
  };
}
