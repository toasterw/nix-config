{
  flake.modules.nixos."hosts/homelab" = {
    config,
    lib,
    vars,
    ...
  }: {
    sops.secrets."tracearr/env".restartUnits = ["podman-tracearr-db.service" "podman-tracearr.service"];

    tracearr = {
      port = 3020;
      corsOrigin = "https://tracearr.${vars.domain}";
      environmentFile = config.sops.secrets."tracearr/env".path;
    };

    restic.paths = lib.optional config.tracearr.enable "${config.tracearr.dataDir}/backups";
  };
}
