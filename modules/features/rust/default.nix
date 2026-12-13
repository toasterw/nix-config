{
  flake.nixosModules.rust = {pkgs, ...}: {
    environment.systemPackages = with pkgs; [
      cargo
      rustc
      gcc
      rust-analyzer
      clippy
      rustfmt
    ];

    environment.variables.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
  };
}
