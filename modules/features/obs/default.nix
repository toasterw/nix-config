{inputs, ...}: let
  mkObs = pkgs:
    inputs.wrappers.lib.wrapPackage {
      inherit pkgs;
      package = pkgs.wrapOBS {
        plugins = with pkgs.obs-studio-plugins; [
          wlrobs
          obs-pipewire-audio-capture
          obs-gstreamer
          obs-vkcapture
        ];
      };
      runtimePkgs = [
        pkgs.ffmpeg-full
      ];
    };
in {
  flake.nixosModules.obs = {pkgs, ...}: {
    environment.systemPackages = [
      (mkObs pkgs)
      pkgs.libva-vdpau-driver
      pkgs.libva-utils
      pkgs.ffmpeg-full
    ];
  };

  perSystem = {pkgs, ...}: {
    packages.obs = mkObs pkgs;
  };
}
