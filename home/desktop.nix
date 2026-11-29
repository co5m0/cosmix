{ inputs, pkgs, ... }:
{
  imports = [ ./hyprland ];

  home = {
    packages = with pkgs; [
      cosmic-files
      hyprshot
      # Interactive `hyprctl` monitor configurator (run: configure-monitor).
      # runtimeInputs are prepended to PATH so the parsing tools are present
      # even when launched from a minimal-env Hyprland keybind; hyprctl itself
      # comes from the running compositor session.
      (pkgs.writeShellApplication {
        name = "configure-monitor";
        runtimeInputs = with pkgs; [
          jq
          fzf
          gnugrep
          gawk
          coreutils
        ];
        text = builtins.readFile ./hypr/configure-monitor.sh;
      })

      inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
      legcord
    ];

    sessionVariables = {
      NIXOS_OZONE_WL = "1";
      MOZ_ENABLE_WAYLAND = "1";
    };

    file.".config/xdg-terminals.list".source = ./xdg-terminals.list;
  };

  # Default browser. Zen ships as zen-beta.desktop (Exec=zen-beta); register it
  # as the handler for web schemes/HTML so links open in Zen everywhere.
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = "zen-beta.desktop";
      "x-scheme-handler/http" = "zen-beta.desktop";
      "x-scheme-handler/https" = "zen-beta.desktop";
      "x-scheme-handler/about" = "zen-beta.desktop";
      "x-scheme-handler/unknown" = "zen-beta.desktop";
      "inode/directory" = "yazi-ghostty.desktop";
    };
  };

  xdg.desktopEntries.yazi-ghostty = {
    name = "Yazi";
    icon = "yazi";
    exec = "ghostty -e yazi %f";
    mimeType = [ "inode/directory" ];
    categories = [
      "System"
      "FileManager"
    ];
  };

  xdg.configFile = {
    "fontconfig/fonts.conf".source = ./fontconfig/fonts.conf;

    # Recursive: ghostty config + themes subdir
    "ghostty" = {
      source = ./ghostty;
      recursive = true;
    };

    # Hyprland clamshell-mode script (referenced by bindl in hyprland binds)
    "hypr/clamshell_mode.sh" = {
      source = ./hypr/clamshell_mode.sh;
      executable = true;
    };
  };

  # Credentials live in GNOME Keyring (unlocked via PAM at login).
  programs.git = {
    package = pkgs.git.override { withLibsecret = true; };
    settings.credential.helper = "libsecret";
  };

  services = {
    ssh-agent.enable = true;
    kdeconnect = {
      enable = true;
      indicator = true;
    };
  };

  # Propagate session env into systemd --user (flatpak portals, etc.)
  # Anchored to hyprland-session.target since native Hyprland reaches
  # graphical-session.target via the former.
  systemd.user.services.fix-dbus-environment = {
    Unit = {
      Description = "Fix DBus environment variables for Wayland session";
      After = [ "hyprland-session.target" ];
      PartOf = [ "hyprland-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.bash}/bin/bash -c '${pkgs.dbus}/bin/dbus-update-activation-environment --systemd WAYLAND_DISPLAY PATH XDG_DATA_DIRS XDG_CURRENT_DESKTOP'";
    };
    Install = {
      WantedBy = [ "hyprland-session.target" ];
    };
  };

  # GTK module on so HM wires xdg paths correctly; DMS matugen writes the
  # actual color overrides.
  gtk = {
    enable = true;
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
  };
}
