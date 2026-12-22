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
  };
}
