let
  vars = import ../_vars.nix;
in {
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    ...
  }: let
    hasSecret = name: config.sops.secrets ? ${name};
  in {
    tracearr = {
      port = 3020;
      corsOrigin = "https://tracearr.${vars.domain}";
      environmentFile = lib.mkIf (hasSecret "tracearr/env") config.sops.secrets."tracearr/env".path;
    };

    restic.paths = lib.optional config.tracearr.enable "${config.tracearr.dataDir}/backups";
  };
}
