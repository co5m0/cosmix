{ lib, pkgs, ... }:
{
  home.packages = with pkgs; [
    dnsutils
    wget
    curl
    unzip
    ripgrep
    fd
    jq
    yq
    tree
    delta
    yazi
    gnupg
    btop
    bat
    gh
    lazygit
  ];

  home.sessionVariables.MANPAGER = "sh -c 'col -bx | bat -l man -p'";

  xdg.configFile = {
    "btop/btop.conf".source = ./btop/btop.conf;
    "lazygit/config.yml".source = ./lazygit/config.yml;
    "yazi/yazi.toml".source = ./yazi/yazi.toml;
    "gh-dash/config.yml".source = ./gh-dash/config.yml;
  };

  programs = {
    fzf.enable = true;
    zoxide = {
      enable = true;
      enableZshIntegration = true;
    };
    zsh = {
      shellAliases = {
        lgit = "lazygit";
        grep = "rg";
      };
      oh-my-zsh.plugins = lib.mkAfter [ "fzf" ];
    };
  };
}
