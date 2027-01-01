{
  flake.modules.nixos.obs = {pkgs, ...}: {
    programs.obs-studio = {
      enable = true;
      plugins = with pkgs.obs-studio-plugins; [
        wlrobs
        obs-pipewire-audio-capture
        obs-gstreamer
        obs-vkcapture
      ];
    };
  };

  flake.modules.darwin.obs = {pkgs, ...}: {
    environment.systemPackages = [
      pkgs.obs-studio
    ];
  };
}
