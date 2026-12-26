{ pkgs, inputs, ... }:

{
  imports = [
    inputs.nixos-crostini.nixosModules.baguette
    ../../modules/nixos/dev.nix
  ];

  networking.hostName = "crostini";

  users.users.co5mo.crostini.enable = true;
  security.sudo.wheelNeedsPassword = false;

  home-manager.users.co5mo = {
    home.packages = [
      inputs.renux.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
    xdg.configFile."renux/themes/Catppuccin Macchiato".source =
      "${pkgs.ghostty}/share/ghostty/themes/Catppuccin Macchiato";
  };

  system.stateVersion = "26.11";
}
