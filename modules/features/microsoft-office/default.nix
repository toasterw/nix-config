{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.darwin.microsoft-office = {
    config,
    lib,
    ...
  }: {
    key = "flake.modules.darwin.microsoft-office";

    imports = [
      flakeConfig.flake.modules.darwin.homebrew
    ];

    homebrew.casks = [
      "microsoft-office"
      "onedrive"
    ];

    system.defaults.CustomUserPreferences."com.microsoft.autoupdate2" = {
      HowToCheck = "Manual";
      DisableInsiderCheckbox = true;
      EnableCheckForUpdatesButton = false;
      StartDaemonOnAppLaunch = false;
      SendAllTelemetryEnabled = false;
      AcknowledgedDataCollectionPolicy = "RequiredDataOnly";
    };

    system.activationScripts.postActivation.text = ''
      # Remove legacy Microsoft AutoUpdate LaunchAgents/Daemons and bundle so macOS does not report background service errors at login.
      _mau_uid=$(/usr/bin/id -u ${lib.escapeShellArg config.system.primaryUser} 2>/dev/null || true)
      if [ -f /Library/LaunchAgents/com.microsoft.update.agent.plist ]; then
        if [ -n "$_mau_uid" ]; then
          /bin/launchctl bootout "gui/$_mau_uid" /Library/LaunchAgents/com.microsoft.update.agent.plist 2>/dev/null || true
        fi
        /bin/rm -f /Library/LaunchAgents/com.microsoft.update.agent.plist
      fi
      if [ -f /Library/LaunchDaemons/com.microsoft.autoupdate.helper.plist ]; then
        /bin/launchctl bootout system /Library/LaunchDaemons/com.microsoft.autoupdate.helper.plist 2>/dev/null || true
        /bin/rm -f /Library/LaunchDaemons/com.microsoft.autoupdate.helper.plist
      fi
      /bin/rm -f /Library/PrivilegedHelperTools/com.microsoft.autoupdate.helper
      /bin/rm -rf "/Library/Application Support/Microsoft/MAU2.0"
    '';
  };
}
