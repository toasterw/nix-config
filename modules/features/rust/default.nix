{config, ...}: {
  flake.modules.generic.rust = {
    pkgs,
    lib,
    ...
  }: {
    environment.systemPackages =
      (with pkgs; [
        cargo
        rustc
        rust-analyzer
        clippy
        rustfmt
      ])
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        pkgs.gcc
      ];

    environment.variables.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
  };

  flake.modules.nixos.rust = config.flake.modules.generic.rust;
  flake.modules.darwin.rust = config.flake.modules.generic.rust;
}
