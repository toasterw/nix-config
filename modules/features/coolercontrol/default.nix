{
  flake.modules.nixos.coolercontrol = {
    pkgs,
    lib,
    ...
  }: {
    programs.coolercontrol.enable = true;

    systemd.services.coolercontrold.serviceConfig.Type = lib.mkForce "exec";

    environment.systemPackages = [
      pkgs.lm_sensors
    ];
  };
}
