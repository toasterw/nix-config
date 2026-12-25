{self, ...}: {
  flake.modules.darwin.macos = {lib, ...}: {
    nixpkgs.hostPlatform = lib.mkDefault "aarch64-darwin";
    system.stateVersion = lib.mkDefault 6;
    system.configurationRevision = self.rev or self.dirtyRev or null;
    security.pam.services.sudo_local.touchIdAuth = lib.mkDefault true;
    homebrew.enable = lib.mkDefault true;
  };
}
