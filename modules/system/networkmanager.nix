{
  flake.modules.nixos.networkmanager = {lib, ...}: {
    options.users.users = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule ({config, ...}: {
          config.extraGroups = lib.mkIf config.isNormalUser ["networkmanager"];
        })
      );
    };

    config = {
      networking.networkmanager.enable = true;
      systemd.services.NetworkManager-wait-online.enable = false;

      boot.kernelModules = ["tcp_bbr"];

      boot.kernel.sysctl = {
        "net.core.default_qdisc" = "fq";
        "net.ipv4.tcp_congestion_control" = "bbr";
      };
    };
  };
}
