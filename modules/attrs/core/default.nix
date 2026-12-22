{config, ...}: let
  mkCommonPackages = pkgs:
    with pkgs; [
      dysk
      file
      iperf3
      unzip
      zip
    ];
in {
  flake.modules.nixos.core = {pkgs, ...}: {
    imports = with config.flake.modules.nixos; [
      bootloader
      firewall
      locale
      nix
      openssh
      users

      btop
      git
      zsh
    ];

    networking.nftables.enable = true;

    environment.systemPackages = mkCommonPackages pkgs;
  };

  flake.modules.darwin.core = {pkgs, ...}: {
    imports = with config.flake.modules.darwin; [
      nix
      users

      btop
      git
      zsh
    ];

    environment.systemPackages = mkCommonPackages pkgs;
  };
}
