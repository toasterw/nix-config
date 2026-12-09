{...}: {
  flake.nixosModules.network = {lib, ...}: {
    networking = {
      networkmanager = {
        enable = true;
        wifi.backend = lib.mkDefault "wpa_supplicant";
      };

      nftables.enable = true;

      firewall = {
        enable = true;
      };
    };
    systemd.services.NetworkManager-wait-online.enable = false;
  };
}
