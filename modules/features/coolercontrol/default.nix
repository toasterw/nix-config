{
  flake.nixosModules.coolercontrol = {pkgs, ...}: {
    programs.coolercontrol.enable = true;

    environment.systemPackages = [
      pkgs.lm_sensors
    ];
  };
}
