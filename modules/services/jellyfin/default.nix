{
  flake.modules.nixos.jellyfin = {
    lib,
    config,
    ...
  }: let
    hwAccel = config.hardware.graphics.enable;
  in {
    users.groups.media = lib.mkDefault {};

    services.jellyfin = {
      enable = true;
      group = lib.mkDefault "media";
      openFirewall = lib.mkDefault false;
      forceEncodingConfig = lib.mkDefault true;
      hardwareAcceleration = lib.mkIf hwAccel {
        enable = lib.mkDefault true;
        type = lib.mkDefault "vaapi";
        device = lib.mkDefault "/dev/dri/renderD128";
      };
      transcoding = lib.mkIf hwAccel {
        enableToneMapping = lib.mkDefault true;
        enableHardwareEncoding = lib.mkDefault true;
        hardwareDecodingCodecs = {
          h264 = lib.mkDefault true;
          hevc = lib.mkDefault true;
          hevc10bit = lib.mkDefault true;
          vp9 = lib.mkDefault true;
          av1 = lib.mkDefault true;
        };
        hardwareEncodingCodecs = {
          hevc = lib.mkDefault true;
          av1 = lib.mkDefault true;
        };
      };
    };

    users.users.jellyfin.extraGroups = lib.optionals hwAccel ["render" "video"];
  };
}
