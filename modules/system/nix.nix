{inputs, ...}: {
  flake.nixosModules.nix = {...}: {
    programs.nix-ld.enable = true;

    nixpkgs.config.allowUnfree = true;

    nix = {
      channel.enable = false;
      optimise.automatic = true;
      registry.nixpkgs.flake = inputs.nixpkgs;
      settings = {
        download-buffer-size = 536870912;
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        trusted-users = [
          "root"
          "@wheel"
        ];
      };
    };
  };
}
