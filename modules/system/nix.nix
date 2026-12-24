{inputs, ...}: let
  commonSettings = {
    connect-timeout = 5;
    download-buffer-size = 536870912;
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    extra-substituters = [
      "https://cache.toaster.nz/homelab"
      "https://nix-community.cachix.org"
    ];
    extra-trusted-public-keys = [
      "homelab:9XgNg5LvoYi/iHp72pYq3+jqGvjCIYJs0NMviuFLZ2A="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };
in {
  flake.modules.nixos.nix = {lib, ...}: {
    nixpkgs.config.allowUnfree = true;

    nix = {
      channel.enable = false;
      optimise.automatic = true;
      registry.nixpkgs.flake = lib.mkDefault inputs.nixpkgs;
      settings =
        commonSettings
        // {
          trusted-users = [
            "root"
            "@wheel"
          ];
        };
    };
  };

  flake.modules.darwin.nix = {lib, ...}: {
    nixpkgs.config.allowUnfree = true;

    nix = {
      enable = true;
      optimise.automatic = true;
      registry.nixpkgs.flake = lib.mkDefault inputs.nixpkgs;
      settings =
        commonSettings
        // {
          trusted-users = [
            "root"
            "@admin"
          ];
        };
    };
  };
}
