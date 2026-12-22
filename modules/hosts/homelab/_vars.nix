let
  pool = "NAS";
  zfsRoot = "/mnt/NAS";
in {
  inherit pool zfsRoot;
  domain = "toaster.nz";
  email = "admin@toaster.nz";
  lanInterface = "enp3s0";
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
