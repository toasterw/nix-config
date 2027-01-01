{config, ...}: let
  mkDevPackages = pkgs:
    with pkgs; [
      age
      alejandra
      antigravity-cli
      antigravity-ide
      antigravity-hub
      jdk25
      python3
      sops
      ssh-to-age
    ];
in {
  flake.modules.nixos.dev = {pkgs, ...}: {
    imports = with config.flake.modules.nixos; [
      nib
      rust
      zed
    ];

    environment.systemPackages =
      mkDevPackages pkgs
      ++ [
        pkgs.intellij-idea
      ];
  };

  flake.modules.darwin.dev = {pkgs, ...}: {
    imports = with config.flake.modules.darwin; [
      nib
      rust
      zed
    ];

    environment.systemPackages =
      mkDevPackages pkgs
      ++ (with pkgs; [
        container
        intellij-idea
        utm
      ]);
  };
}
