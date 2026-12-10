{
  inputs,
  moduleWithSystem,
  ...
}: {
  flake.nixosModules.discord = moduleWithSystem ({self', ...}: {
    pkgs,
    lib,
    ...
  }: {
    environment.systemPackages =
      lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
        self'.packages.discord
      ]
      ++ [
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

          # Discord 1.0.171 removed the legacy JS moduleUpdater (which honored
          # SKIP_MODULE_UPDATE + ~/.config/discord/<ver>/modules). Point the new
          # loader directly at our Nix store modules dir.
          ${pkgs.jq}/bin/jq \
            --arg root "$out/opt/Discord/modules" \
            '. + {disableUpdater: true, localModulesRoot: $root}' \
            "$out/opt/Discord/resources/build_info.json" \
            > "$out/opt/Discord/resources/build_info.json.tmp"
          mv "$out/opt/Discord/resources/build_info.json.tmp" \
            "$out/opt/Discord/resources/build_info.json"
        '';
    });

    patchedDiscord = baseDiscord.override {
      unwrappedDiscord = patchedUnwrapped;
    };

    discordPhoenix = pkgs.callPackage ./_discord-phoenix.nix {};
  in {
    packages =
      lib.optionalAttrs pkgs.stdenv.hostPlatform.isx86_64 {
        discord = inputs.wrappers.lib.wrapPackage {
          inherit pkgs;
          package = patchedDiscord;
          aliases = ["discord"];
        };
      }
      // {
        discord-phoenix = inputs.wrappers.lib.wrapPackage {
          inherit pkgs;
          package = discordPhoenix;
        };
      };

    apps.update-discord-phoenix = {
      type = "app";
      program = "${discordPhoenix.passthru.updateScript}";
    };
  };
}
