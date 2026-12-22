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
    services.vaultwarden = {
      config.DOMAIN = "https://vault.${vars.domain}";
      environmentFile = lib.mkIf (hasSecret "vaultwarden/env") config.sops.secrets."vaultwarden/env".path;
    };

    pterodactyl-panel = {
      appUrl = "https://panel.${vars.domain}";
      appKeyFile = lib.mkIf (hasSecret "pterodactyl/app-key") config.sops.secrets."pterodactyl/app-key".path;
      database.passwordFile = lib.mkIf (hasSecret "pterodactyl/db-password") config.sops.secrets."pterodactyl/db-password".path;
    };

    services.atticd = {
      environmentFile = lib.mkIf (hasSecret "attic/env") config.sops.secrets."attic/env".path;
      settings.storage = {
        type = "local";
        path = vars.atticDir;
      };
    };

    attic.prebuild = {
      targets = [
        "nixosConfigurations.nixos.config.system.build.toplevel"
        "nixosConfigurations.asahi.config.system.build.toplevel"
      ];
      tokenFile = lib.mkIf (hasSecret "attic/push-token") config.sops.secrets."attic/push-token".path;
    };

    restic = {
      paths = [
        "/var/lib/nixos-containers/qbittorrent/var/lib/qBittorrent"
      ];
      local = lib.mkIf (hasSecret "restic/password") {
        repository = "${vars.backupDir}/homelab";
        passwordFile = config.sops.secrets."restic/password".path;
        requiresMountsFor = [vars.backupDir];
      };
    };
  };
}
