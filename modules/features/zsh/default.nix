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
      skipGlobalRC = pkgs.stdenv.hostPlatform.isLinux;
      env = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        NOSYSZSHRC = "1";
      };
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
        ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
          if [[ -x /opt/homebrew/bin/brew ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv zsh)"
          fi
        ''}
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

  flake.modules.darwin.zsh = {pkgs, ...}: let
    # Beat nix-darwin's default unwrapped pkgs.zsh in system.path.
    zsh = pkgs.lib.hiPrio (mkZsh pkgs);
  in {
    environment = {
      shells = [zsh];
      systemPackages = [zsh];
    };
  };

  perSystem = {pkgs, ...}: {
    packages.zsh = mkZsh pkgs;
  };
}
