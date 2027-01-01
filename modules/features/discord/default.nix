{inputs, ...}: {
  flake.modules.nixos.discord = {
    pkgs,
    lib,
    ...
  }: let
    discord-phoenix = pkgs.callPackage "${inputs.discord-phoenix}/pkgs/by-name/di/discord-phoenix/package.nix" {};
  in {
    environment.systemPackages = lib.optionals (pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux) [
      (pkgs.discord.override {
        withVencord = true;
      })
      discord-phoenix
    ];
  };

  flake.modules.darwin.discord = {pkgs, ...}: {
    environment.systemPackages = [
      pkgs.discord
    ];
  };
}
