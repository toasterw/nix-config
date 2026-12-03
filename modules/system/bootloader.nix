{inputs, ...}: {
  flake.nixosModules.bootloader = {
    pkgs,
    lib,
    ...
  }: {
    imports = [
      inputs.lanzaboote.nixosModules.lanzaboote
    ];

    boot = {
      lanzaboote = {
        enable = true;
        pkiBundle = "/var/lib/sbctl";
      };

      loader = {
        systemd-boot.enable = lib.mkForce false;
        efi = {
          canTouchEfiVariables = true;
        };
      };
    };

    environment.systemPackages = [
      pkgs.sbctl
    ];
  };
}
