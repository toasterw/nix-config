{
  inputs,
  moduleWithSystem,
  ...
}: {
  flake.nixosModules.zsh = moduleWithSystem ({self', ...}: {
    programs.zsh = {
      enable = true;
      package = self'.packages.zsh;
    };

    users.defaultUserShell = self'.packages.zsh;
  });

  perSystem = {
    pkgs,
    lib,
    ...
  }: let
    fzfInit = pkgs.runCommand "fzf-zsh-init.zsh" {} ''
      ${lib.getExe pkgs.fzf} --zsh > "$out"
    '';
    zoxideInit = pkgs.runCommand "zoxide-zsh-init.zsh" {} ''
      ${lib.getExe pkgs.zoxide} init zsh --cmd cd > "$out"
    '';
  in {
    packages.zsh = inputs.wrappers.wrappers.zsh.wrap {
      inherit pkgs;
      skipGlobalRC = true;
      hmSessionVariables = null;
      runtimePkgs = [
        pkgs.fzf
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
        bindkey -e
        [[ -r /etc/zinputrc ]] && source /etc/zinputrc
        bindkey '^[[1;5C' forward-word
        bindkey '^[[1;5D' backward-word

        HISTFILE="$HOME/.zsh_history"
        HISTSIZE=10000
        SAVEHIST=10000
        setopt HIST_IGNORE_ALL_DUPS SHARE_HISTORY HIST_FCNTL_LOCK
        HISTORY_IGNORE="(rm *|pkill *|cp *)"

        ZSH_CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
        ZSH_COMPDUMP="$ZSH_CACHE_DIR/.zcompdump"
        [[ -d "$ZSH_CACHE_DIR" ]] || mkdir -p "$ZSH_CACHE_DIR"

        autoload -Uz compinit
        () {
          setopt local_options extended_glob
          if [[ -n $ZSH_COMPDUMP(#qN.mh-24) ]]; then
            compinit -C -d "$ZSH_COMPDUMP"
          else
            compinit -d "$ZSH_COMPDUMP"
          fi
        }
        zstyle ':completion:*' menu select
        zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'

        setopt PROMPT_SUBST
        autoload -Uz add-zsh-hook vcs_info
        +vi-git-dirty() {
          if [[ -n "''${hook_com[staged]}" || -n "''${hook_com[unstaged]}" ]]; then
            hook_com[misc]=' %F{yellow}✗%f'
          else
            hook_com[misc]=""
          fi
        }
        zstyle ':vcs_info:*' enable git
        zstyle ':vcs_info:git:*' check-for-changes true
        zstyle ':vcs_info:git:*' unstagedstr '1'
        zstyle ':vcs_info:git:*' stagedstr '1'
        zstyle ':vcs_info:git*+set-message:*' hooks git-dirty
        zstyle ':vcs_info:git:*' formats ' %B%F{blue}git:(%f%%b%F{red}%b%f%B%F{blue})%f%%b%m'
        zstyle ':vcs_info:git:*' actionformats ' %B%F{blue}git:(%f%%b%F{red}%b|%a%f%B%F{blue})%f%%b%m'
        add-zsh-hook precmd vcs_info

        _nix_prompt=""
        if [[ -n "''${IN_NIX_SHELL:-}" || -n "''${NIX_SHELL_ACTIVE:-}" ]]; then
          _nix_prompt="%B%F{blue} %f%b"
        fi
        PROMPT="''${_nix_prompt}%(?:%B%F{green}➜%f%b :%B%F{red}➜%f%b ) %F{cyan}%c%f\''${vcs_info_msg_0_} "

        f () {
          local -a env_vars=(NIX_SHELL_ACTIVE=1)
          local -a nix_flags=()
          local -a args=()

          for arg in "$@"; do
            if [[ "$arg" == "-i" ]]; then
              env_vars+=(NIXPKGS_ALLOW_UNFREE=1)
              nix_flags+=(--impure)
            else
              args+=("$arg")
            fi
          done

          if [[ ''${#args[@]} -eq 0 ]]; then
            if [[ -f flake.nix ]]; then
              env "''${env_vars[@]}" nix develop "''${nix_flags[@]}"
            else
              env "''${env_vars[@]}" nix-shell
            fi
          else
            env "''${env_vars[@]}" nix shell "''${nix_flags[@]}" "''${args[@]/#/nixpkgs#}"
          fi
        }

        if [[ -n "$KITTY_INSTALLATION_DIR" ]]; then
          export KITTY_SHELL_INTEGRATION="enabled"
          autoload -Uz -- "$KITTY_INSTALLATION_DIR"/shell-integration/zsh/kitty-integration
          kitty-integration
          unfunction kitty-integration
        fi

        source "${pkgs.zsh-you-should-use}/share/zsh/plugins/you-should-use/you-should-use.plugin.zsh"
        source "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
        source "${pkgs.zsh-nix-shell}/share/zsh-nix-shell/nix-shell.plugin.zsh"

        source "${fzfInit}"
        source "${zoxideInit}"

        source "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
      '';
    };
  };
}
