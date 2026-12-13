{...}: {
  flake.nixosModules.network = {...}: {
    networking = {
      networkmanager.enable = true;
      nftables.enable = true;
    };
    systemd.services.NetworkManager-wait-online.enable = false;
  };
}
