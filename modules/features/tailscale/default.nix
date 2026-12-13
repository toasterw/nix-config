{
  flake.nixosModules.tailscale = {
    lib,
    config,
    ...
  }: {
    options.tailscale.trustInterface = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to add the Tailscale interface to networking.firewall.trustedInterfaces.";
    };

    config = {
      services.tailscale = {
        enable = true;
        openFirewall = true;
        useRoutingFeatures = lib.mkDefault "client";
      };

      networking.firewall.trustedInterfaces = lib.mkIf config.tailscale.trustInterface [
        config.services.tailscale.interfaceName
      ];

      systemd.services.tailscaled.serviceConfig.Environment = [
        "TS_DEBUG_FIREWALL_MODE=nftables"
      ];
    };
  };
}
