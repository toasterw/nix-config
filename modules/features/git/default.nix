let
  mkGlobalGitignore = pkgs:
    pkgs.writeText "gitignore" ''
      .DS_Store
      ._.DS_Store
    '';

  mkSystemGitSettings = {
    pkgs,
    lib,
    gpgSign,
    includePersonalIdentity ? true,
  }:
    lib.optionalAttrs includePersonalIdentity {
      user = {
        name = "toasterw";
        email = "71234319+toasterw@users.noreply.github.com";
      };
    }
    // {
      gpg.format = "openpgp";
      commit.gpgSign = gpgSign;
      tag.gpgSign = gpgSign;
      core.excludesFile = "${mkGlobalGitignore pkgs}";
    };
in {
  flake.modules.nixos.git = {
    pkgs,
    lib,
    config,
    ...
  }: {
    programs.git = {
      enable = true;
      config = mkSystemGitSettings {
        inherit pkgs lib;
        gpgSign = config.programs.gnupg.agent.enable;
        includePersonalIdentity = (config.primaryUser or null) != "admin";
      };
    };
  };

  flake.modules.darwin.git = {
    pkgs,
    lib,
    config,
    ...
  }: {
    environment = {
      systemPackages = [pkgs.git];
      etc."gitconfig".text = lib.generators.toGitINI (
        mkSystemGitSettings {
          inherit pkgs lib;
          gpgSign = config.programs.gnupg.agent.enable;
        }
      );
      variables.GIT_CONFIG_SYSTEM = "/etc/gitconfig";
    };
  };
}
