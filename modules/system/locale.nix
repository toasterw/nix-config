{...}: {
  flake.nixosModules.locale = {lib, ...}: let
    regionalLocale = "en_NZ.UTF-8";
  in {
    time.timeZone = lib.mkDefault "Pacific/Auckland";
    i18n = {
      defaultLocale = lib.mkDefault "en_US.UTF-8";
      extraLocaleSettings = lib.genAttrs [
        "LC_ADDRESS"
        "LC_IDENTIFICATION"
        "LC_MEASUREMENT"
        "LC_MONETARY"
        "LC_NAME"
        "LC_NUMERIC"
        "LC_PAPER"
        "LC_TELEPHONE"
        "LC_TIME"
      ] (_: lib.mkDefault regionalLocale);
    };
  };
}
