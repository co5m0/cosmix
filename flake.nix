{
  description = "co5mo hosts — pluto (laptop), plutovm (VM), akira (Mac mini), yoru (OrbStack VM), crostini (ChromeOS Baguette VM)";

  # Hyprland binary cache — applies during `nix build`/`nixos-rebuild` even
  # before the system-level substituters in hosts/common.nix have been
  # activated (matters on the very first install).
  # Per the wiki (https://wiki.hypr.land/Nix/Cachix/) we deliberately do NOT
  # override hyprland's nixpkgs input — that would defeat the cache.
  nixConfig = {
    extra-substituters = [ "https://hyprland.cachix.org" ];
    extra-trusted-public-keys = [
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
    ];
  };

  inputs = {
    # Single channel: nixos-unstable.
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # tuigreet pinned to nixpkgs 26.11.20260805, which carries tuigreet 0.9.1.
    # tuigreet 0.11.0 arrived with nixpkgs 26.11.20260816 on 2026-08-17 and
    # breaks greetd login: the greeter fires an auth request for the remembered
    # user seconds after start, then drops its greetd socket
    # ("pam_conv: i/o error: Connection refused"), so no session ever opens.
    # Deliberately NOT `follows nixpkgs` — the older tree is the whole point.
    # Drop this input once tuigreet ships a fix.
    nixpkgs-tuigreet.url = "github:nixos/nixpkgs/b7c2ada94fe99c15b0dbcf4d11fd7850b957a436";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # home-manager master tracks unstable.
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Compositor + shell
    # Pinned to a release tag for stable cache hits — `main` would change
    # between flake updates and force fresh compiles each time.
    hyprland.url = "github:hyprwm/Hyprland/v0.57.1";

    # Pinned to /stable per upstream NixOS-flake docs:
    # https://danklinux.com/docs/dankmaterialshell/nixos-flake
    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    oh-my-tmux = {
      url = "github:gpakosz/.tmux";
      flake = false;
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Dagger CLI (containerized CI/CD)
    dagger = {
      url = "github:dagger/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # numtide LLM-agent packaged CLIs (provides `pi`)
    llm-agents.url = "github:numtide/llm-agents.nix";

    vegadiff.url = "github:co5m0/vegadiff";
    renux.url = "github:co5m0/renux";
    rex.url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";

    vicinae.url = "github:vicinaehq/vicinae";

    jailed-agents.url = "github:andersonjoseph/jailed-agents";

    worktrunk = {
      url = "github:max-sixty/worktrunk";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-crostini = {
      url = "github:co5m0/nixos-crostini";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      nix-darwin,
      ...
    }@inputs:
    let
      homeManager = {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "backup";
        home-manager.extraSpecialArgs = { inherit inputs; };
        home-manager.users.co5mo.imports = [ ./home/core.nix ];
      };

      mkNixos =
        system: host:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            home-manager.nixosModules.home-manager
            homeManager
            ./modules/nixos/base.nix
            host
          ];
        };
    in
    {
      # pluto    — T14 laptop: Hyprland desktop + dev.
      # plutovm  — manual-install QEMU VM of pluto.
      # yoru     — disposable OrbStack VM on akira: dev only.
      # crostini — ChromeOS Baguette VM: dev only.
      nixosConfigurations = {
        pluto = mkNixos "x86_64-linux" ./hosts/pluto;
        plutovm = mkNixos "x86_64-linux" ./hosts/plutovm;
        yoru = mkNixos "aarch64-linux" ./hosts/yoru;
        crostini = mkNixos "x86_64-linux" ./hosts/crostini;
      };

      # akira — Mac mini: macOS settings + apps, Determinate Nix.
      darwinConfigurations.akira = nix-darwin.lib.darwinSystem {
        specialArgs = { inherit inputs; };
        modules = [
          home-manager.darwinModules.home-manager
          homeManager
          ./hosts/akira
        ];
      };

      devShells.x86_64-linux =
        let
          pkgs = import nixpkgs {
            system = "x86_64-linux";
            config.allowUnfree = true;
          };
        in
        {
          dev-tools = pkgs.mkShell {
            name = "dev-tools";
            packages = with pkgs; [
              pciutils
              util-linux
              lm_sensors
              mesa-demos
              vulkan-tools
              glmark2
              vkmark
              stress-ng
              htop
              fastfetch
            ];
            shellHook = ''
              echo "Entering Persistent Nix Shell: dev-tools"
              echo "Available commands: lspci, glxinfo, vulkaninfo, stress-ng, glmark2, vkmark, htop."
            '';
          };
        };
    };
}
