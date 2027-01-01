{moduleWithSystem, ...}: let
  mkKopuzDarwin = pkgs:
    pkgs.stdenvNoCC.mkDerivation rec {
      pname = "kopuz";
      version = "1.5.0";

      src = pkgs.fetchurl {
        url = "https://github.com/Kopuz-org/kopuz/releases/download/v${version}/Kopuz-SwiftUI_${version}_aarch64.dmg";
        sha256 = "171345d4df44525830c6e44eeffabe14db1149e79b9b1e3dabf17caadc1b4864";
      };

      nativeBuildInputs = [pkgs._7zz];
      sourceRoot = ".";

      installPhase = ''
        runHook preInstall
        mkdir -p "$out/Applications"
        cp -r *.app "$out/Applications/"
        runHook postInstall
      '';

      meta = {
        description = "Kopuz - A modern music player (SwiftUI macOS client)";
        homepage = "https://github.com/Kopuz-org/kopuz";
        platforms = pkgs.lib.platforms.darwin;
      };
    };
in {
  flake.modules.nixos.kopuz = moduleWithSystem ({inputs', ...}: {
    nix.settings = {
      extra-substituters = ["https://kopuz.cachix.org"];
      extra-trusted-public-keys = [
        "kopuz.cachix.org-1:J2X3AnAYhKTJW5S3aCLoA1ckonQXVNZMQvhZA0YAufw="
      ];
    };

    environment.systemPackages = [
      inputs'.kopuz.packages.default
    ];
  });

  flake.modules.darwin.kopuz = {pkgs, ...}: {
    environment.systemPackages = [
      (mkKopuzDarwin pkgs)
    ];
  };
}
