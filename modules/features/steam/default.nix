{
  flake.modules.nixos.steam = {lib, ...}: {
    programs.steam = {
      enable = true;
      localNetworkGameTransfers.openFirewall = lib.mkDefault true;
      protontricks.enable = true;
    };

    programs.gamescope.enable = true;
  };
}
