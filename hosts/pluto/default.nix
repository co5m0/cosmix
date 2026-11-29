{ pkgs, inputs, ... }:

{
  imports = [
    inputs.rex.nixosModules.default
    ./hardware.nix
    ./amd-optimization.nix
    ./amd-suspend-fix.nix
    ../../modules/nixos/standalone.nix
    ../../modules/nixos/desktop.nix
    ../../modules/nixos/dev.nix
  ];
  home-manager.users.co5mo.imports = [
    ../../home/workstation.nix
  ];

  networking.hostName = "pluto";

  services.rex.enable = true;
  users.users.co5mo.extraGroups = [ "rex" ];
  home-manager.users.co5mo = {
    home.packages = [
      inputs.renux.packages.${pkgs.stdenv.hostPlatform.system}.default
      pkgs.nvtopPackages.amd
      pkgs.powertop
    ];
    xdg.configFile = {
      "rex/init.lua".source = ../../home/rex/init.lua;
      "rex/layouts.lua".source = ../../home/rex/layouts.lua;
      "renux/themes/Catppuccin Macchiato".source =
        "${pkgs.ghostty}/share/ghostty/themes/Catppuccin Macchiato";
    };
  };

  # --- Boot (T14 Strix Point specifics) ---
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernelParams = [
    "mem_sleep_default=s2idle"
    "btusb.enable_autosuspend=n"
  ];
  boot.kernelModules = [ "sch_cake" ];

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };
  boot.loader.timeout = 3;
  boot.loader.efi.canTouchEfiVariables = true;

  # --- Laptop services ---
  services.fprintd.enable = true;
  services.fstrim.enable = true;
  services.fwupd.enable = true;

  system.stateVersion = "25.11";
}
