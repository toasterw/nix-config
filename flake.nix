{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew = {
      url = "github:zhaofengli/nix-homebrew";
    };
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree = {url = "github:vic/import-tree";};

    wrappers = {
      url = "github:nix-community/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pre-commit.inputs.flake-compat.follows = "flake-compat";
      inputs.crane.follows = "crane";
      inputs.rust-overlay.follows = "rust-overlay";
    };

    nixos-apple-silicon = {
      url = "github:nix-community/nixos-apple-silicon";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
    };

    helium = {
      url = "github:clamlum/helium-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    discord-phoenix = {
      url = "github:nixos/nixpkgs/pull/600743/head";
      flake = false;
    };

    ladybird-pr = {
      url = "github:nixos/nixpkgs/pull/584562/head";
      flake = false;
    };

    kopuz = {
      url = "github:kopuz-org/kopuz";
      inputs.crane.follows = "crane";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-overlay.follows = "rust-overlay";
    };

    mango = {
      url = "github:toasterw/mango";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.wrappers.follows = "wrappers";
    };

    cachyos-eac = {
      url = "github:toasterw/cachyos-eac-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    wings = {
      url = "github:toasterw/wings-flake";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };

    crane = {
      url = "github:ipetkov/crane";
    };
    flake-compat = {
      url = "github:NixOS/flake-compat";
      flake = false;
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nvidia-vaapi-driver-src = {
      url = "github:elFarto/nvidia-vaapi-driver";
      flake = false;
    };

    librepods-src = {
      url = "github:librepods-org/librepods";
      flake = false;
    };

    pterodactyl-panel-src = {
      url = "github:pterodactyl/panel/v2.0.0";
      flake = false;
    };

    badger-src = {
      url = "github:fosrl/badger/v1.2.0";
      flake = false;
    };

    fronius-modbus-src = {
      url = "github:callifo/fronius_modbus";
      flake = false;
    };

    private = {
      url = "git+ssh://git@github.com/toasterw/nix-private.git";
      flake = false;
    };

    nib = {
      url = "github:manic-systems/nib";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake
    {inherit inputs;}
    (inputs.import-tree ./modules);
}
