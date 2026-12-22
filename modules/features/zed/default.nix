{
  inputs,
  config,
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
  flake.modules.generic.zed = {pkgs, ...}: {
    environment.systemPackages = [
      (mkZed pkgs)
    ];
  };

  flake.modules.nixos.zed = config.flake.modules.generic.zed;
  flake.modules.darwin.zed = config.flake.modules.generic.zed;

  perSystem = {pkgs, ...}: {
    packages.zed = mkZed pkgs;
  };
}
