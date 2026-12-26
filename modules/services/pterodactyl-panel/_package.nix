{
  pkgs,
  src,
  version ? "2.0.0",
}: let
  php = pkgs.php83.withExtensions ({
    enabled,
    all,
  }:
    pkgs.lib.unique (
      enabled
      ++ (with all; [
        bcmath
        curl
        dom
        gd
        intl
        mbstring
        pdo
        pdo_mysql
        posix
        simplexml
        tokenizer
        xmlwriter
        zip
      ])
    ));

  frontend = pkgs.buildNpmPackage {
    pname = "pterodactyl-panel-frontend";
    inherit version src;

    nodejs = pkgs.nodejs_22;

    npmDepsHash = "sha256-LaHRfN1CHsqW2Y0ATUOLbjrRH/FblQ7yz+0OOnCzEqc=";

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r public/. $out/
      runHook postInstall
    '';
  };
in
  php.buildComposerProject2 (finalAttrs: {
    pname = "pterodactyl-panel";
    inherit version src;

    vendorHash = "sha256-vCohpqBA0kBo2LHq68oQxP1MmFA+uggFSCrlsoTQrrI=";

    postInstall = ''
      substituteInPlace $out/share/php/${finalAttrs.pname}/config/app.php \
        --replace-fail "'version' => 'canary'," "'version' => '${finalAttrs.version}',"
      cp -r --no-preserve=mode ${frontend}/. \
        $out/share/php/${finalAttrs.pname}/public/
    '';

    passthru = {
      inherit frontend php;
    };
  })
