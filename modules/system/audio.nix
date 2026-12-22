{
  flake.modules.nixos.audio = {pkgs, ...}: {
    security.rtkit.enable = true;

    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = pkgs.stdenv.hostPlatform.isx86_64;
      pulse.enable = true;
    };

    environment.systemPackages = [
      pkgs.alsa-utils
      pkgs.easyeffects
      pkgs.pavucontrol
    ];
  };
}
