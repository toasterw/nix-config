{
  flake.modules.nixos.iperf3 = {
    lib,
    ...
  }: {
    services.iperf3 = {
      enable = true;
      openFirewall = lib.mkDefault true;
    };
  };
}
