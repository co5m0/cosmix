{ lib, ... }:

{
  nixpkgs.hostPlatform = "aarch64-darwin";
  nixpkgs.config.allowUnfree = true;

  # Determinate Nix owns the daemon and /etc/nix/nix.conf.
  nix.enable = false;

  networking.hostName = "akira";
  networking.computerName = "akira";

  system.primaryUser = "co5mo";
  users.users.co5mo.home = "/Users/co5mo";

  # Open-source tailscaled: the only macOS variant that can run a Tailscale SSH server.
  services.tailscale.enable = true;

  home-manager.users.co5mo = {
    programs.git.settings.credential.helper = "osxkeychain";

    # zsh reads ~/.config/zsh, so the line OrbStack adds to ~/.zprofile never runs.
    programs.zsh.profileExtra = ''
      source ~/.orbstack/shell/init.zsh 2>/dev/null || :
    '';
    # Restore the CLI path injected by Rex after zsh startup setup.
    programs.zsh.initContent = lib.mkAfter ''
      if [ -n "$REX_BIN_DIR" ]; then
        export PATH="$REX_BIN_DIR:$PATH"
      fi
    '';

    # Home Manager owns ~/.ssh/config. Load the Rex guard first.
    programs.ssh.includes = [
      "/Users/co5mo/.config/rex/ssh_config"
      "~/.orbstack/ssh/config"
    ];
    # Keychain stores the key passphrase; IgnoreUnknown keeps non-Apple ssh working.
    programs.ssh.matchBlocks."*" = {
      addKeysToAgent = "yes";
      extraOptions = {
        IgnoreUnknown = "UseKeychain";
        UseKeychain = "yes";
      };
    };

    # The Rex app is installed by hand; only its config is managed here.
    xdg.configFile = {
      "rex/init.lua".source = ../../home/rex/init.lua;
      "rex/layouts.lua".source = ../../home/rex/layouts.lua;
    };
  };

  system.stateVersion = 6;
}
