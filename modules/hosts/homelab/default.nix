{
  config,
  inputs,
  ...
}: {
  flake.nixosConfigurations.homelab = inputs.nixpkgs-stable.lib.nixosSystem {
    modules = with config.flake.modules.nixos; [
      config.flake.modules.nixos."hosts/homelab"
      config.flake.modules.nixos."users/admin"

      server
      zfs
      nfs-server
      samba
      intel-arc
      pangolin
      pihole
      jellyfin
      navidrome
      tracearr
      servarr
      seerr
      immich
      vaultwarden
      home-assistant
      restic
      attic
      pterodactyl-panel
      wings
      wireguard-server
    ];
  };
}
