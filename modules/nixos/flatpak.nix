{ inputs, ... }:

{
  imports = [ inputs.nix-flatpak.nixosModules.nix-flatpak ];

  services.flatpak = {
    enable = true;
    remotes = [
      {
        name = "flathub";
        location = "https://flathub.org/repo/flathub.flatpakrepo";
      }
    ];
    packages = [
      "com.spotify.Client"

      # Browsers (sandboxed)
      "org.chromium.Chromium"

      # Common comms/chat (optional - uncomment if needed)
      "org.telegram.desktop"
      # Discord installed natively via home.nix (better Wayland screen sharing)

      # Notes/PKM (optional - uncomment if needed)
      "md.obsidian.Obsidian"

      # OBS
      "com.obsproject.Studio"

      # Stalck
      "com.slack.Slack"

      # Secrets (optional - uncomment if needed)
      # "org.keepassxc.KeePassXC"

      # Gaming (optional - uncomment if needed)
      # "com.valvesoftware.Steam"
    ];
    update.onActivation = true;
    uninstallUnmanaged = true;
  };
}
