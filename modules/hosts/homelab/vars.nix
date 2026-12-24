let
  pool = "NAS";
  zfsRoot = "/mnt/NAS";
  physicalInterface = "enp10s0";
  lanVlanId = 3;
  # RFC 4193 ULA /48 prefix (used for WireGuard IPv6).
  ulaPrefix = "fd53:96e2:5169";
  # One NZ DHCPv6-PD /56 delegated by the Omada ER605 (:f101::/64 Main LAN, :f103::/64 Homelab VLAN 3).
  guaPrefix = "2407:7000:af9a:f100::/56";
  homelabIpv4 = "192.168.2.10";
  homelabIpv6 = "2407:7000:af9a:f103::10";
  wgAddress6 = "${ulaPrefix}:100::1/64";
  # Ryzen 9 5900X CCD 1 (6C/12T), keeping CCD 0 (0-5,12-17) clear for game servers & interactive services.
  ccd1Cpus = "6-11,18-23";

  vars = {
    inherit pool zfsRoot physicalInterface lanVlanId ulaPrefix guaPrefix homelabIpv4 homelabIpv6 wgAddress6 ccd1Cpus;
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
      "2407:7000:af9a:f101::/64"
      "2407:7000:af9a:f103::/64"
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
