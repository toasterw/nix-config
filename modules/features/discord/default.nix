{moduleWithSystem, ...}: {
  flake.nixosModules.discord = moduleWithSystem ({self', ...}: {
    pkgs,
    lib,
    ...
  }: {
    environment.systemPackages =
      lib.optionals (pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux) [
        self'.packages.discord
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        self'.packages.discord-phoenix
      ];
  });

  perSystem = {
    pkgs,
    lib,
    ...
  }: let
    discordPatcher = pkgs.writers.writePython3 "discord-krisp-patcher" {
      libraries = with pkgs.python3Packages; [
        pyelftools
        capstone
      ];
      flakeIgnore = [
        "E265" # from nix-shell shebang
        "E501" # line too long (82 > 79 characters)
        "F403" # ‘from module import *’ used; unable to detect undefined names
        "F405" # name may be undefined, or defined from star imports: module
      ];
    } (builtins.readFile ../../../resources/krisp-patcher.py);

    baseDiscord = pkgs.discord.override {
      withVencord = true;
      # withOpenASAR = true;
    };

    patchedUnwrapped = baseDiscord.passthru.unwrappedDiscord.overrideAttrs (old: {
      postFixup =
        (old.postFixup or "")
        + ''
          ${pkgs.findutils}/bin/find "$out/opt/Discord/modules" \
            -name 'discord_krisp.node' -exec ${discordPatcher} {} \;
        '';
    });

    patchedDiscord = baseDiscord.override {
      unwrappedDiscord = patchedUnwrapped;
    };

    discordPhoenix = pkgs.callPackage ./_discord-phoenix.nix {};
  in {
    packages =
      lib.optionalAttrs (pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux) {
        discord = patchedDiscord;
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        discord-phoenix = discordPhoenix;
      };

    apps = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      update-discord-phoenix = {
        type = "app";
        program = "${discordPhoenix.passthru.updateScript}";
      };
    };
  };
}
