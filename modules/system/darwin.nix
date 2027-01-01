{self, ...}: {
  flake.modules.darwin.darwin = {
    config,
    lib,
    ...
  }: let
    cfg = config.darwin.codesign;
  in {
    key = "flake.modules.darwin.darwin";

    options.darwin = {
      codesign = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Re-sign unsigned or ad-hoc-signed bundles in /Applications/Nix Apps at activation time.";
        };

        identity = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Code signing identity name or SHA-1 hash. When null, auto-detects the primary user's Apple Development certificate.";
        };
      };

      disableSparkleUpdates = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Bundle identifiers for which Sparkle automatic update checks are disabled.";
      };
    };

    config = {
      nixpkgs.hostPlatform = lib.mkDefault "aarch64-darwin";
      system.stateVersion = lib.mkDefault 6;
      system.configurationRevision = self.rev or self.dirtyRev or null;
      security.pam.services.sudo_local.touchIdAuth = lib.mkDefault true;

      system.defaults.CustomUserPreferences = lib.genAttrs config.darwin.disableSparkleUpdates (_: {
        SUEnableAutomaticChecks = false;
        SUAutomaticallyUpdate = false;
        SUAllowsAutomaticUpdates = false;
      });

      system.activationScripts.postActivation.text = lib.mkIf cfg.enable ''
        echo "signing unsigned/ad-hoc Nix Apps..." >&2
        _codesign_user=${lib.escapeShellArg config.system.primaryUser}
        _codesign_uid=$(/usr/bin/id -u "$_codesign_user")
        _codesign_keychain="/Users/$_codesign_user/Library/Keychains/login.keychain-db"
        _codesign_identity=${lib.escapeShellArg (
          if cfg.identity != null
          then cfg.identity
          else ""
        )}

        if [ -z "$_codesign_identity" ]; then
          _codesign_identity=$(/bin/launchctl asuser "$_codesign_uid" /usr/bin/sudo --set-home --user="$_codesign_user" \
            /usr/bin/security find-identity -v -p codesigning "$_codesign_keychain" 2>/dev/null \
            | /usr/bin/awk '/"Apple Development:/ { print $2; exit }')
        fi

        if [ -z "$_codesign_identity" ]; then
          echo "warning: no Apple Development signing identity found for $_codesign_user; skipping Nix Apps signing" >&2
        else
          for _app in "/Applications/Nix Apps"/*.app; do
            [ -d "$_app" ] || continue

            _sig_info=$(/usr/bin/codesign -dv --verbose=2 "$_app" 2>&1 || true)
            if echo "$_sig_info" | /usr/bin/grep -q "^Authority=" \
              && /usr/bin/codesign --verify --deep --strict "$_app" >/dev/null 2>&1; then
              continue
            fi

            echo "  signing $(/usr/bin/basename "$_app")..." >&2
            /bin/chmod -R u+w "$_app"
            /usr/sbin/chown -R "$_codesign_user" "$_app"
            if ! /bin/launchctl asuser "$_codesign_uid" /usr/bin/sudo --set-home --user="$_codesign_user" \
              /usr/bin/codesign --force --deep --keychain "$_codesign_keychain" --sign "$_codesign_identity" --timestamp=none "$_app" >/dev/null; then
              echo "warning: failed to codesign $_app" >&2
            fi
            /usr/sbin/chown -R root:admin "$_app"
            /bin/chmod -R a-w "$_app"
          done
        fi
      '';
    };
  };
}
