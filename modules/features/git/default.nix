let
  mkGlobalGitignore = pkgs:
    pkgs.writeText "gitignore" ''
      .DS_Store
      ._.DS_Store
    '';

  mkSystemGitSettings = {
    pkgs,
    gpgSign,
  }: {
    user = {
      name = "toasterw";
      email = "71234319+toasterw@users.noreply.github.com";
    };
    gpg.format = "openpgp";
    commit.gpgSign = gpgSign;
    tag.gpgSign = gpgSign;
    core.excludesFile = "${mkGlobalGitignore pkgs}";
  };
in {
  flake.modules.nixos.git = {
    pkgs,
    config,
    ...
  }: {
    programs.git = {
      enable = true;
      config = mkSystemGitSettings {
        inherit pkgs;
        gpgSign = config.programs.gnupg.agent.enable;
      };
    };
  };

  flake.modules.darwin.git = {
    pkgs,
    lib,
    ...
  }: {
    environment = {
      systemPackages = [pkgs.git];
      etc."gitconfig".text = lib.generators.toGitINI (
        mkSystemGitSettings {
          inherit pkgs;
          gpgSign = false;
        }
      );
      variables.GIT_CONFIG_SYSTEM = "/etc/gitconfig";
    };
  };
}
