{self, ...}: let
  imports = with self.nixosModules; [
    rust
    zed
  ];
in {
  flake.nixosModules.dev = {pkgs, ...}: {
    inherit imports;

    environment.systemPackages = with pkgs; [
      alejandra
      antigravity-cli
      antigravity-ide
      antigravity-hub
      jdk25
      intellij-idea
      nil
      nixd
      nixfmt
      python3
    ];
  };
}
