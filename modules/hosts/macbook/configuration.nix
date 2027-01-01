{
  config,
  inputs,
  ...
}: let
  flakeConfig = config;
  macbook = (import inputs.private).macbook or {};
in {
  flake.modules.darwin."hosts/macbook" = {
    config,
    lib,
    ...
  }: {
    imports = [
      flakeConfig.flake.modules.darwin.homebrew
    ];

    networking = {
      hostName = lib.mkIf (macbook ? hostName) macbook.hostName;
      localHostName = lib.mkIf (macbook ? localHostName) macbook.localHostName;
      computerName = lib.mkIf (macbook ? computerName) macbook.computerName;
    };

    environment.variables.NH_DARWIN_FLAKE = "${config.users.users.${config.system.primaryUser}.home}/nix-config#macbook";

    homebrew.casks = [
      "prolific-pl2303"
    ];
  };
}
