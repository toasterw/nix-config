{
  inputs,
  moduleWithSystem,
  ...
}: let
  mkZed = pkgs:
    if pkgs.stdenv.hostPlatform.isLinux
    then
      inputs.wrappers.lib.wrapPackage {
        inherit pkgs;
        package = pkgs.zed-editor;
        # Provide qmlls (QML language server) on PATH for Zed on Linux.
        runtimePkgs = [
          pkgs.kdePackages.qtdeclarative
        ];
      }
    else pkgs.zed-editor;
in {
  flake.modules.nixos.zed = moduleWithSystem (
    {inputs', ...}: {
      pkgs,
      lib,
      ...
    }: let
      nibZedExtension = inputs'.nib.packages.zed-extension;
    in {
      environment.systemPackages = [
        (mkZed pkgs)
      ];

      systemd.user.services.zed-nib-extension = {
        description = "Link nib Zed extension into Zed extensions directory";
        wantedBy = ["default.target"];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = pkgs.writeShellScript "install-zed-nib-extension" ''
            set -euo pipefail
            ext_dir="''${XDG_DATA_HOME:-$HOME/.local/share}/zed/extensions"
            nib_link="$ext_dir/installed/nib"
            nib_target=${lib.escapeShellArg "${nibZedExtension}"}

            if [ "$(readlink "$nib_link" 2>/dev/null || true)" != "$nib_target" ]; then
              mkdir -p "$ext_dir/installed"
              rm -rf "$nib_link"
              ln -s "$nib_target" "$nib_link"
              rm -f "$ext_dir/index.json"
            fi
          '';
        };
      };
    }
  );

  flake.modules.darwin.zed = moduleWithSystem (
    {inputs', ...}: {
      config,
      pkgs,
      lib,
      ...
    }: let
      nibZedExtension = inputs'.nib.packages.zed-extension;
    in {
      environment.systemPackages = [
        (mkZed pkgs)
      ];

      system.activationScripts.postActivation.text = ''
        _zed_user=${lib.escapeShellArg config.system.primaryUser}
        _zed_ext_dir="/Users/$_zed_user/Library/Application Support/Zed/extensions"
        _zed_nib_link="$_zed_ext_dir/installed/nib"
        _zed_nib_target=${lib.escapeShellArg "${nibZedExtension}"}

        if [ "$(/usr/bin/readlink "$_zed_nib_link" 2>/dev/null || true)" != "$_zed_nib_target" ]; then
          echo "linking nib Zed extension..." >&2
          /usr/bin/sudo --set-home --user="$_zed_user" /bin/mkdir -p "$_zed_ext_dir/installed"
          /bin/rm -rf "$_zed_nib_link"
          /usr/bin/sudo --set-home --user="$_zed_user" /bin/ln -s "$_zed_nib_target" "$_zed_nib_link"
          /bin/rm -f "$_zed_ext_dir/index.json"
        fi
      '';
    }
  );

  perSystem = {pkgs, ...}: {
    packages.zed = mkZed pkgs;
  };
}
