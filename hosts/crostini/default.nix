{ inputs, ... }:

{
  imports = [
    inputs.nixos-crostini.nixosModules.baguette
    ../../modules/nixos/dev.nix
  ];

  networking.hostName = "crostini";

  users.users.co5mo.crostini.enable = true;
  security.sudo.wheelNeedsPassword = false;

  system.stateVersion = "26.11";
}
