{ config, pkgs, ... }:
{
  # sops disabled — re-enable once the age key is in place at
  # /home/co5mo/.config/sops/age/keys.txt and uncomment all `config.sops.*`
  # references throughout this file.
  # imports = [ inputs.sops-nix.homeManagerModules.sops ];
  #
  # sops = {
  #   age.keyFile = "/home/co5mo/.config/sops/age/keys.txt";
  #   defaultSopsFile = ./secrets/secrets.yaml;
  #   secrets.github_token = { };
  #   secrets.gitlab_token = { };
  # };

  home = {
    # Bare neovim (no HM module): init.lua + lazy.nvim manage plugins at
    # runtime. See xdg.configFile."nvim" below.
    packages = [ pkgs.neovim ];

    sessionVariables = {
      # Locale + editors
      LANG = "en_US.UTF-8";
      LC_CTYPE = "en_US.UTF-8";
      LC_ALL = "en_US.UTF-8";
      EDITOR = "nvim";
      PAGER = "less -FirSwX";
    };

    stateVersion = "25.11";
  };

  xdg.enable = true;

  xdg.configFile = {
    # Neovim — recursive deploy. lazy.nvim bootstraps from init.lua at first
    # launch and pulls plugins per lazy-lock.json. .neoconf.json is the
    # neoconf.nvim per-project LSP config schema. Conductor markdown files
    # are user notes (kept alongside config).
    "nvim" = {
      source = ./nvim;
      recursive = true;
    };
  };

  programs = {
    ssh = {
      enable = true;
      enableDefaultConfig = false;
      # matchBlocks."*" = {
      #   addKeysToAgent = "yes";
      #   forwardAgent = false;
      #   compression = false;
      #   serverAliveInterval = 0;
      #   serverAliveCountMax = 3;
      #   hashKnownHosts = false;
      #   userKnownHostsFile = "~/.ssh/known_hosts";
      #   controlMaster = "no";
      #   controlPath = "~/.ssh/master-%r@%n:%p";
      #   controlPersist = "no";
      # };
    };

    git = {
      enable = true;
      settings = {
        alias = {
          co = "checkout";
          br = "branch";
          ci = "commit";
          st = "status";
        };

        user.name = "co5mo";
        user.email = "marioconsalvo1@gmail.com";
        core.editor = "nvim";
        init.defaultBranch = "master";

        pull.rebase = true;
        push.autoSetupRemote = true;

        diff = {
          algorithm = "histogram";
          colorMoved = "plain";
          mnemonicPrefix = true;
        };
        commit.verbose = true;
        column.ui = "auto";
        branch.sort = "-committerdate";
        tag.sort = "-version:refname";
        rerere = {
          enabled = true;
          autoupdate = true;
        };
      };
    };

    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      dotDir = "${config.xdg.configHome}/zsh";

      shellAliases = {
        ll = "ls -l";
        la = "ls -a";
        switch = "sudo ${
          if pkgs.stdenv.hostPlatform.isDarwin then "darwin-rebuild" else "nixos-rebuild"
        } switch --flake ~/.nix";
        update = "sudo nix flake update --flake ~/.nix";
        rless = "less -r";
        vim = "nvim";
        vi = "nvim";
        cls = "clear";
      };

      sessionVariables = {
        EDITOR = "nvim";
        TERMINFO = "$HOME/.terminfo";
        TERM = "xterm-256color";
        NNN_FCOLORS = "D4DEB778E79F9F67D2E5E5D2";
      };

      history = {
        size = 10000;
        path = "$HOME/.zsh_history";
      };

      oh-my-zsh = {
        enable = true;
        theme = "agnoster";
        plugins = [
          "git"
          "docker"
          "aws"
          "extract"
          "terraform"
          "gh"
          "vi-mode"
          "kubectl"
        ];
        extraConfig = ''
          PROMPT="$PROMPT\$(vi_mode_prompt_info)"
          RPROMPT="\$(vi_mode_prompt_info)$RPROMPT"
        '';
      };

      initContent = ''
        if command -v tmux &> /dev/null && [ -z "$TMUX" ] && [ -z "$REX_BLOCK" ]; then
          tmux attach-session -t default || tmux new-session -s default
        fi

        DEFAULT_USER=$USER
        VI_MODE_RESET_PROMPT_ON_MODE_CHANGE=true
        MODE_INDICATOR="%F{white}N%f"
        INSERT_MODE_INDICATOR="%F{yellow}I%f"
        VI_MODE_SET_CURSOR=true
        prompt_context(){}
        prompt_dir(){
            prompt_segment cyan $CURRENT_FG '%~'
        }
        ch(){
            curl https://raw.githubusercontent.com/cheat/cheatsheets/refs/heads/master/$1
        }
        function n() {
            local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
            command yazi "$@" --cwd-file="$tmp"
            IFS= read -r -d "" cwd < "$tmp"
            [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
            rm -f -- "$tmp"
        }
      '';
    };

    home-manager.enable = true;
  };
}
