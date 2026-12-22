{config, ...}: let
  mkDevPackages = pkgs:
    with pkgs; [
      alejandra
      antigravity-cli
      antigravity-ide
      antigravity-hub
      jdk25
      nixd
      python3
    ];
in {
  flake.modules.nixos.dev = {pkgs, ...}: {
    imports = with config.flake.modules.nixos; [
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
      rust
      zed
    ];

    environment.systemPackages = mkDevPackages pkgs;

    homebrew = {
      enable = true;
      casks = [
        "intellij-idea"
      ];
    };
  };
}
