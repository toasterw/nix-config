{
  inputs,
  pkgs,
  lib,
  fileManager,
}: let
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
in
  inputs.wrappers.lib.wrapPackage ({config, ...}: {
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
  })
