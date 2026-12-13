{...}: {
  flake.nixosModules.audio = {pkgs, ...}: {
    security.rtkit.enable = true;

    services.pulseaudio.enable = false;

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

    security.pam.loginLimits = [
      {
        domain = "@audio";
        item = "rtprio";
        type = "-";
        value = "95";
      }
      {
        domain = "@audio";
        item = "memlock";
        type = "-";
        value = "unlimited";
      }
    ];
  };
}
