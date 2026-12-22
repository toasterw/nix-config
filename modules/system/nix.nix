{inputs, ...}: let
  commonSettings = {
    download-buffer-size = 536870912;
    experimental-features = [
      "nix-command"
      "flakes"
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
