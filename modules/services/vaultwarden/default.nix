{
  flake.modules.nixos.vaultwarden = {lib, ...}: {
    services.vaultwarden = {
      enable = true;
      backupDir = lib.mkDefault "/var/backup/vaultwarden";
      config = {
        ROCKET_ADDRESS = lib.mkDefault "127.0.0.1";
        ROCKET_PORT = lib.mkDefault 8222;
        ROCKET_LOG = lib.mkDefault "warn";
        SIGNUPS_ALLOWED = lib.mkDefault false;
      };
    };
  };
}
