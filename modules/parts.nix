{
  inputs,
  lib,
  ...
}: {
  options.hosts = lib.mkOption {
    type = lib.types.lazyAttrsOf (
      lib.types.lazyAttrsOf lib.types.deferredModule
    );
    default = {};
    description = "Host-scoped NixOS modules grouped as hosts.<host>.<part>.";
  };

  config = {
    systems = [
      "x86_64-linux"
      "aarch64-linux"
    ];

    perSystem = {system, ...}: {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    };
  };
}
