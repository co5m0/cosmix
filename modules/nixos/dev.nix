{ pkgs, ... }:

{
  home-manager.users.co5mo.imports = [ ../../home/dev.nix ];

  virtualisation.docker.enable = true;
  users.users.co5mo.extraGroups = [ "docker" ];

  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
  ];

  documentation.dev.enable = true;
}
