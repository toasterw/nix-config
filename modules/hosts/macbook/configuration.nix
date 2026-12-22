{
  flake.modules.darwin."hosts/macbook" = {
    networking = {
      hostName = "macbook";
      localHostName = "macbook";
      computerName = "MacBook";
    };

    homebrew = {
      enable = true;
      casks = [
        "appcleaner"
        "betterdisplay"
        "bitwarden"
        "iina"
        "keka"
        "orion"
        "postman"
        "prismlauncher"
        "transmission"
        "utm"
        "vesktop"
      ];
    };
  };
}
