{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
in
{
  home = {
    packages = with pkgs; [
      gcc
      gnumake

      # --- Languages / toolchains ---
      nodejs_24
      corepack_24
      typescript
      go
      gopls
      rustup
      uv
      lua-language-server
      yaml-language-server
      (python3.withPackages (p: [ p.ipython ]))

      # --- Nix tooling ---
      # sops
      nil
      nixfmt
      statix

      # --- Cloud / infra ---
      pulumi-bin

      # --- Kubernetes ---
      kubectl
      k9s
      kind

      lazysql

      # --- LLM CLIs ---
      inputs.llm-agents.packages.${system}.pi
      inputs.llm-agents.packages.${system}.antigravity-cli

      # --- Dev Tools ---
      inputs.dagger.packages.${system}.dagger
      inputs.worktrunk.packages.${system}.worktrunk

      # --- Manpages ---
      man-pages
      man-pages-posix
    ];

    sessionPath = [
      "$HOME/.cargo/bin"
      "$HOME/.npm-global/bin"
      "$HOME/.local/share/flutter/bin"
    ];

    file = {
      ".npmrc".text = ''
        prefix=${config.home.homeDirectory}/.npm-global
        cache=${config.home.homeDirectory}/.cache/npm
      '';

      ".pi/agent/agents/Explore.md".source = ./pi/agent/agents/Explore.md;
      ".pi/agent/skills" = {
        source = ./pi/agent/skills;
        recursive = true;
      };
    }
    # pi writes to its JSON files, so link the repo copies instead of the read-only store.
    // lib.genAttrs [
      ".pi/web-search.json"
      ".pi/agent/open-tui.json"
      ".pi/agent/settings.json"
    ] (p: {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.nix/home/pi/${lib.removePrefix ".pi/" p}";
    });
  };

  programs.zsh = {
    shellAliases = {
      tf = "terraform";
      k = "kubectl";
      lsql = "lazysql";
    };

    # npm global installs must not target /nix/store
    sessionVariables = {
      NPM_CONFIG_PREFIX = "$HOME/.npm-global";
      NPM_CONFIG_CACHE = "$HOME/.cache/npm";
    };

    initContent = lib.mkMerge [
      (lib.mkBefore ''
        typeset -U path PATH
        path=("$HOME/.local/share/flutter/bin" $path)
      '')
      ''
        # npm global binaries
        export PATH="$HOME/.npm-global/bin:$PATH"
      ''
    ];
  };
}
