{
  flake.modules.nixos.gnupg = {
    programs.gnupg.agent.enable = true;
  };

  flake.modules.darwin.gnupg = {pkgs, ...}: {
    programs.gnupg.agent.enable = true;
    environment.systemPackages = [pkgs.pinentry_mac];
  };
}
