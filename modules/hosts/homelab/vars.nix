let
  pool = "NAS";
  zfsRoot = "/mnt/NAS";
  physicalInterface = "enp10s0";
  lanVlanId = 3;
  # RFC 4193 ULA /48 prefix (:1::/64 Main LAN, :3::/64 Homelab VLAN 3, :100::/64 WireGuard).
  ulaPrefix = "fd53:96e2:5169";

  vars = {
    inherit pool zfsRoot physicalInterface lanVlanId;
    domain = "toaster.nz";
    email = "admin@toaster.nz";
    lanInterface = "${physicalInterface}.${toString lanVlanId}";
    homelabIpv4 = "192.168.2.10";
    homelabIpv6 = "${ulaPrefix}:3::10";
    wgAddress6 = "${ulaPrefix}:100::1/64";
    # Ryzen 9 5900X CCD 1 (6C/12T), keeping CCD 0 (0-5,12-17) clear for game servers & interactive services.
    ccd1Cpus = "6-11,18-23";
    trustedSubnets = [
      "192.168.0.0/24"
      "192.168.2.0/24"
      "10.100.0.0/24"
      "${ulaPrefix}:1::/64"
      "${ulaPrefix}:3::/64"
      "${ulaPrefix}:100::/64"
    ];
    mediaDir = "${zfsRoot}/media";
    storageDir = "${zfsRoot}/storage";
    immichDir = "${zfsRoot}/immich";
    timeMachineDir = "${zfsRoot}/timemachine";
    backupDir = "${zfsRoot}/backup";
    atticDir = "${zfsRoot}/attic";
  };
in {
  flake.modules.nixos."hosts/homelab" = {
    _module.args.vars = vars;
  };
}
