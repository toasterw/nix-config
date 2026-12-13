{inputs, ...}: {
  flake.nixosModules.udiskie = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.udiskie;
    isPlasma6 = config.services.desktopManager.plasma6.enable;
    fileManager =
      if cfg.fileManager == "auto"
      then
        (
          if isPlasma6
          then "dolphin"
          else "nautilus"
        )
      else cfg.fileManager;

    eventHook = pkgs.writeShellScript "udiskie-event-hook" ''
      event="$1"
      mount_path="$2"
      is_external="$3"
      is_luks_cleartext="$4"
      is_loop="$5"
      is_ignored="$6"

      if [ "$event" = "device_mounted" ] \
        && [ -n "$mount_path" ] \
        && [ "$is_loop" = "False" ] \
        && [ "$is_ignored" = "False" ] \
        && { [ "$is_external" = "True" ] || [ "$is_luks_cleartext" = "True" ]; }; then
        if command -v ${lib.escapeShellArg fileManager} >/dev/null 2>&1; then
          exec ${lib.escapeShellArg fileManager} "$mount_path"
        fi
      fi
    '';

    udiskiePackage = inputs.wrappers.lib.wrapPackage ({config, ...}: {
      inherit pkgs;
      package = pkgs.udiskie;

      constructFiles.config = {
        relPath = "config.yml";
        content = ''
          program_options:
            automount: false
            notify: true
            tray: auto
            file_manager: ${fileManager}
            password_prompt: builtin:gui
            event_hook:
              - ${eventHook}
              - "{event}"
              - "{mount_path}"
              - "{is_external}"
              - "{is_luks_cleartext}"
              - "{is_loop}"
              - "{is_ignored}"

          device_config:
            - is_luks_cleartext: true
              automount: true

          notifications:
            timeout: 5

          notification_actions:
            device_added:
              - mount
              - unlock
            device_mounted:
              - browse
        '';
      };

      flagSeparator = "=";
      flags."--config" = config.constructFiles.config.path;
    });
  in {
    options.udiskie = {
      fileManager = lib.mkOption {
        type = lib.types.enum [
          "auto"
          "nautilus"
          "dolphin"
        ];
        default = "auto";
        description = ''
          File manager used by udiskie to open mounted removable drives.
          "auto" selects "dolphin" when KDE Plasma 6 is enabled, and "nautilus" otherwise.
        '';
      };
    };

    config = {
      services.udisks2.enable = true;

      systemd.user.services.udiskie = lib.mkIf (!isPlasma6) {
        description = "Removable media manager (udiskie)";
        after = ["graphical-session.target"];
        partOf = ["graphical-session.target"];
        wantedBy = ["graphical-session.target"];

        # Inherit the user session PATH (including /run/current-system/sw/bin) so
        # udiskie and the event hook can locate the host's configured file manager.
        path = lib.mkForce [];

        serviceConfig = {
          ExecStart = lib.getExe udiskiePackage;
          Restart = "on-failure";
          RestartSec = 2;
        };
      };
    };
  };
}
