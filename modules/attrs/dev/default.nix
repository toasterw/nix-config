{
  flake.nixosModules.dev = {pkgs, ...}: {
    environment.systemPackages = with pkgs; [
      alejandra
      antigravity-cli
      antigravity-ide
      antigravity-hub
      cargo
      jdk25
      intellij-idea
      nixd
      python3
      rustc
      rustPlatform.rustLibSrc
    ];
  };
}
