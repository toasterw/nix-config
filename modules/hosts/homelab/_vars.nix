let
  pool = "NAS";
  zfsRoot = "/mnt/NAS";
  physicalInterface = "enp10s0";
  lanVlanId = 3;
  # RFC 4193 ULA /48 prefix (configure this same /48 on your router: :1::/64 Main LAN, :3::/64 Homelab VLAN 3).
  ulaPrefix = "fd53:96e2:5169";
  homelabIpv4 = "192.168.2.10";
  homelabIpv6 = "${ulaPrefix}:3::10";
  wgAddress6 = "${ulaPrefix}:100::1/64";
in {
  inherit pool zfsRoot physicalInterface lanVlanId ulaPrefix homelabIpv4 homelabIpv6 wgAddress6;
  domain = "toaster.nz";
  email = "admin@toaster.nz";
  lanInterface =
    if lanVlanId != null
    then "${physicalInterface}.${toString lanVlanId}"
    else physicalInterface;
  trustedSubnets = [
    "192.168.0.0/24"
    "192.168.2.0/24"
    "10.100.0.0/24"
    "${ulaPrefix}::/48"
  ];
  mediaDir = "${zfsRoot}/media";
  storageDir = "${zfsRoot}/storage";
  immichDir = "${zfsRoot}/immich";
  timeMachineDir = "${zfsRoot}/timemachine";
  backupDir = "${zfsRoot}/backup";
  atticDir = "${zfsRoot}/attic";
}
