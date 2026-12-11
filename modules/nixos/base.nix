{ pkgs, inputs, ... }:

{
  nix = {
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;

      max-jobs = "auto";
      cores = 0;

      trusted-users = [ "root" ];

      keep-outputs = true;
      keep-derivations = true;

      substituters = [ "https://cache.nixos.org" ];
      trusted-public-keys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ];
    };
    registry.nixpkgs.flake = inputs.nixpkgs;
  };

  time.timeZone = "Europe/Rome";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "it_IT.UTF-8";
    LC_IDENTIFICATION = "it_IT.UTF-8";
    LC_MEASUREMENT = "it_IT.UTF-8";
    LC_MONETARY = "it_IT.UTF-8";
    LC_NAME = "it_IT.UTF-8";
    LC_NUMERIC = "it_IT.UTF-8";
    LC_PAPER = "it_IT.UTF-8";
    LC_TELEPHONE = "it_IT.UTF-8";
    LC_TIME = "it_IT.UTF-8";
  };

  home-manager.users.co5mo.imports = [ ../../home/cli.nix ];

  users.users.co5mo = {
    isNormalUser = true;
    description = "co5mo";
    extraGroups = [ "wheel" ];
    shell = pkgs.zsh;
  };
  programs.zsh.enable = true;

  environment.systemPackages = [ pkgs.git ];

  # coreutils is a multicall binary that dispatches on argv0; Rex starts commands
  # with a login argv0 ("-env"), so /usr/bin/env must not depend on argv0.
  environment.usrbinenv = "${pkgs.writeScript "env" ''
    #!${pkgs.runtimeShell}
    exec ${pkgs.coreutils}/bin/coreutils --coreutils-prog=env "$@"
  ''}";

  nixpkgs.config.allowUnfree = true;

  documentation.man.cache.enable = true;

  # NOTE: system.stateVersion is set per host.
}
