{
  self,
  moduleWithSystem,
  ...
}: {
  flake.nixosModules.wings = moduleWithSystem ({inputs', ...}: {
    imports = [
      self.nixosModules.docker
    ];

    environment.systemPackages = [
      inputs'.wings.packages.default
    ];

    networking.firewall = {
      allowedTCPPorts = [
        8080
        2022
      ];
    };

    systemd.services.wings = {
      description = "Pterodactyl Wings daemon";
      after = ["docker.service"];
      partOf = ["docker.service"];
      requires = ["docker.service"];
      startLimitIntervalSec = 180;
      startLimitBurst = 30;
      serviceConfig = {
        User = "root";
        ConfigurationDirectory = "pterodactyl";
        RuntimeDirectory = "wings";
        WorkingDirectory = "/etc/pterodactyl";
        LimitNOFILE = 4096;
        ExecStart = "${inputs'.wings.packages.default}/bin/wings";
        Restart = "on-failure";
        RestartSec = "5s";
      };
      wantedBy = ["multi-user.target"];
    };
  });
}
