{inputs, ...}: let
  mkZsh = pkgs: let
    inherit (pkgs) lib;
    fzfInit = pkgs.runCommand "fzf-zsh-init.zsh" {} ''
      ${lib.getExe pkgs.fzf} --zsh > "$out"
    '';
    zoxideInit = pkgs.runCommand "zoxide-zsh-init.zsh" {} ''
      ${lib.getExe pkgs.zoxide} init zsh --cmd cd > "$out"
    '';
  in
    inputs.wrappers.wrappers.zsh.wrap {
      inherit pkgs;
      skipGlobalRC = true;
      hmSessionVariables = null;
      runtimePkgs = [
        pkgs.bat
        pkgs.fzf
        pkgs.lsd
        pkgs.zoxide
      ];
      zshAliases = {
        cat = lib.getExe pkgs.bat;
        ls = lib.getExe pkgs.lsd;
        ll = "${lib.getExe pkgs.lsd} -l";
        g = "git";
        ga = "git add";
        gaa = "git add --all";
        gb = "git branch";
        gc = "git commit --verbose";
        gcm = "git commit --message";
        gco = "git checkout";
        gd = "git diff";
        gds = "git diff --staged";
        gf = "git fetch";
        gl = "git pull";
        glog = "git log --oneline --decorate --graph";
        gp = "git push";
        grb = "git rebase";
        grs = "git restore";
        gst = "git status";
        gsta = "git stash push";
        gstp = "git stash pop";
        gsw = "git switch";
      };
      zshrc.content = ''
        ${builtins.readFile ./zshrc.zsh}
        source "${pkgs.zsh-you-should-use}/share/zsh/plugins/you-should-use/you-should-use.plugin.zsh"
        source "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
        source "${pkgs.zsh-nix-shell}/share/zsh-nix-shell/nix-shell.plugin.zsh"

        source "${fzfInit}"
        source "${zoxideInit}"

        source "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
      '';
    };
in {
  flake.modules.nixos.zsh = {pkgs, ...}: let
    zsh = mkZsh pkgs;
  in {
    programs.zsh = {
      enable = true;
      package = zsh;
    };

    users.defaultUserShell = zsh;
  };

  flake.modules.darwin.zsh = {
    config,
    lib,
    pkgs,
    ...
  }: let
    zsh = mkZsh pkgs;
  in {
    # Disable nix-darwin's default zsh module so unwrapped pkgs.zsh is not duplicated in systemPackages.
    programs.zsh.enable = false;

    system.activationScripts.postActivation.text = ''
      _zsh_user=${lib.escapeShellArg config.system.primaryUser}
      _zsh_shell="/run/current-system/sw/bin/zsh"
      _cur_shell=$(/usr/bin/dscl . -read "/Users/$_zsh_user" UserShell 2>/dev/null | /usr/bin/awk '{print $2}')
      if [ "$_cur_shell" != "$_zsh_shell" ]; then
        echo "setting login shell for $_zsh_user to $_zsh_shell..." >&2
        /usr/bin/chsh -s "$_zsh_shell" "$_zsh_user"
      fi
    '';

    environment = {
      shells = [zsh];
      pathsToLink = ["/share/zsh"];
      systemPackages = [
        zsh
        pkgs.nix-zsh-completions
      ];
      etc."zshenv" = {
        text = ''
          # /etc/zshenv: managed by modules/features/zsh.
          if [ -n "''${__ETC_ZSHENV_SOURCED-}" ]; then return; fi
          __ETC_ZSHENV_SOURCED=1

          if [[ -o rcs ]]; then
            if [ -z "''${__NIX_DARWIN_SET_ENVIRONMENT_DONE-}" ]; then
              . ${config.system.build.setEnvironment}
            fi

            for p in ''${(z)NIX_PROFILES}; do
              fpath=($p/share/zsh/site-functions $p/share/zsh/$ZSH_VERSION/functions $p/share/zsh/vendor-completions $fpath)
            done
          fi

          if test -f /etc/zshenv.local; then
            source /etc/zshenv.local
          fi
        '';
        knownSha256Hashes = [
          "d07015be6875f134976fce84c6c7a77b512079c1c5f9594dfa65c70b7968b65f"
          "4e8f7cb9b699511f4ba5f9d5f8de1c9f5efb5c607de88faf5f58b8b9cb38edbf"
        ];
      };
    };
  };

  perSystem = {pkgs, ...}: {
    packages.zsh = mkZsh pkgs;
  };
}
