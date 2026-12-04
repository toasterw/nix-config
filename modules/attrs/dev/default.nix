{
  flake.nixosModules.dev = {pkgs, ...}: {
    environment.systemPackages = with pkgs; [
      alejandra
      antigravity-cli
      antigravity-ide
      cargo
      jdk25
      jetbrains.idea
      nixd
      python3
      rustc
      rustPlatform.rustLibSrc
    ];
  };
}
