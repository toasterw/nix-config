{
  config,
  inputs,
  ...
}: let
  flakeConfig = config;
in {
  flake.modules.darwin.homebrew = {
    config,
    lib,
    ...
  }: {
    key = "flake.modules.darwin.homebrew";

    imports = [
      inputs.nix-homebrew.darwinModules.nix-homebrew
      flakeConfig.flake.modules.darwin.users
    ];

    nix-homebrew = {
      enable = true;
      enableRosetta = false;
      user = config.system.primaryUser;
      autoMigrate = true;
      mutableTaps = false;
      enableBashIntegration = false;
      enableFishIntegration = false;
      enableZshIntegration = false;
      extraEnv = {
        HOMEBREW_NO_ANALYTICS = "1";
        HOMEBREW_NO_AUTO_UPDATE = "1";
      };
      taps = {
        "homebrew/homebrew-core" = inputs.homebrew-core;
        "homebrew/homebrew-cask" = inputs.homebrew-cask;
      };
    };

    homebrew = {
      enable = true;
      taps = builtins.attrNames config.nix-homebrew.taps;
      greedyCasks = true;
      global.autoUpdate = false;
      onActivation = {
        autoUpdate = false;
        upgrade = true;
        cleanup = "uninstall";
      };
    };

    assertions = [
      {
        assertion = config.homebrew.brews == [];
        message = "Homebrew formulae (homebrew.brews) are disallowed; install CLI tools via Nix instead.";
      }
    ];
  };
}
