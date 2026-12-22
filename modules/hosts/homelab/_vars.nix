let
  pool = "NAS";
  zfsRoot = "/mnt/NAS";
  physicalInterface = "enp10s0";
  lanVlanId = 3;
in {
  inherit pool zfsRoot physicalInterface lanVlanId;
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
  ];
  mediaDir = "${zfsRoot}/media";
  storageDir = "${zfsRoot}/storage";
  immichDir = "${zfsRoot}/immich";
  timeMachineDir = "${zfsRoot}/timemachine";
  backupDir = "${zfsRoot}/backup";
  atticDir = "${zfsRoot}/attic";
}
