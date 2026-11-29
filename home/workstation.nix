# Full workstation extras (pluto, plutovm) that the new hosts do not get.
{ inputs, pkgs, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
in
{
  home = {
    packages = with pkgs; [
      tmux

      awscli2
      aws-vault
      ssm-session-manager-plugin

      lazydocker

      (pkgs.writeShellApplication {
        name = "agents";
        runtimeInputs = with pkgs; [
          jq
          fzf
          gawk
          coreutils
          tmux
          neovim
        ];
        text = builtins.readFile ./agents/agents.sh;
      })

      inputs.llm-agents.packages.${system}.claude-code
      # inputs.llm-agents.packages.${system}.codex
      rtk
      fence

      inputs.vegadiff.packages.${system}.vegadiff
      inputs.no-mistakes.packages.${system}.default

      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      font-awesome
      nerd-fonts.jetbrains-mono
      nerd-fonts.fira-code
      nerd-fonts.meslo-lg
      nerd-fonts.symbols-only
    ];

    sessionVariables.NO_MISTAKES_TELEMETRY = "0";

    file = {
      ".tmux.conf".source = "${inputs.oh-my-tmux}/.tmux.conf";
      ".tmux.conf.local".source = ./tmux/conf.local;
    };
  };

  programs.git.settings = {
    merge.tool = "vegadiff";
    mergetool.vegadiff = {
      cmd = ''vegadiff "$BASE" "$LOCAL" "$REMOTE" "$MERGED"'';
      trustExitCode = true;
    };
  };

  programs.zsh.shellAliases.ldocker = "lazydocker";
}
