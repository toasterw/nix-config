{
  flake.nixosModules.iperf3 = {
    lib,
    config,
    pkgs,
    ...
  }: let
    cfg = config.services.iperf3;
  in {
    services.iperf3 = {
      enable = true;
      openFirewall = lib.mkDefault true;
    };

    networking.firewall.allowedUDPPorts = lib.mkIf cfg.openFirewall [cfg.port];

    environment.systemPackages = [
      pkgs.iperf3
    ];
  };
}
