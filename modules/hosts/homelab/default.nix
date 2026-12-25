{
  config,
  inputs,
  ...
}: {
  flake.nixosConfigurations.homelab = inputs.nixpkgs-stable.lib.nixosSystem {
    modules =
      [
        config.flake.modules.nixos."hosts/homelab"
        config.flake.modules.nixos."users/admin"
      ]
      ++ (with config.flake.modules.nixos; [
        server
        zfs
        podman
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
      ]);
  };
}
