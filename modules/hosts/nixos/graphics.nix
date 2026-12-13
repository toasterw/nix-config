{
  hosts.nixos.graphics = {pkgs, ...}: {
    environment.systemPackages = [
      pkgs.furmark
      pkgs.nvidia_oc
    ];

    systemd.services.nvidia-oc = {
      description = "NVIDIA Overclocking Service";
      after = [
        "nvidia-persistenced.service"
        "systemd-udev-settle.service"
      ];
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.nvidia_oc}/bin/nvidia_oc set --index 0 --power-limit 400000 --freq-offset 350 --mem-offset 6000";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
