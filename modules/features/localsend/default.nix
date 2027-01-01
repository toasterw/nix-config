{
  flake.modules.nixos.localsend = {lib, ...}: {
    programs.localsend = {
      enable = true;
      openFirewall = lib.mkDefault true;
    };
  };

  flake.modules.darwin.localsend = {pkgs, ...}: {
    environment.systemPackages = [
      pkgs.localsend
    ];
  };
}
