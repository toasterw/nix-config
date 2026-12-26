{
  flake.modules.nixos.networkd = {lib, ...}: {
    networking = {
      useNetworkd = true;
      useDHCP = lib.mkDefault false;
    };

    systemd.network.wait-online = {
      enable = lib.mkDefault true;
      anyInterface = lib.mkDefault true;
    };

    boot.kernelModules = [ "tcp_bbr" ];

    boot.kernel.sysctl = {
      "net.core.default_qdisc" = "fq";
      "net.ipv4.tcp_congestion_control" = "bbr";
    };
  };
}
