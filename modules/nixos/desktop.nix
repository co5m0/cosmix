{
  config,
  pkgs,
  inputs,
  ...
}:

let
  system = pkgs.stdenv.hostPlatform.system;
  pkgs-hypr = inputs.hyprland.inputs.nixpkgs.legacyPackages.${system};
in
{
  imports = [
    inputs.hyprland.nixosModules.default
    # System-wide DankMaterialShell — places quickshell configs in
    # /etc/xdg/quickshell/dms (per upstream docs).
    inputs.dms.nixosModules.dank-material-shell
    inputs.vicinae.nixosModules.default
    ./flatpak.nix
  ];

  home-manager.users.co5mo.imports = [ ../../home/desktop.nix ];

  # Hyprland Cachix (https://wiki.hypr.land/Nix/Cachix/) — the Hyprland
  # flake isn't built by Hydra, so without this every rebuild compiles
  # mesa/ffmpeg/Hyprland from source.
  nix.settings = {
    substituters = [
      "https://hyprland.cachix.org"
      "https://vicinae.cachix.org"
    ];
    trusted-substituters = [
      "https://hyprland.cachix.org"
      "https://vicinae.cachix.org"
    ];
    trusted-public-keys = [
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
    ];
  };

  # legcord's build pulls in pnpm, which nixos-unstable currently marks insecure
  # (CVE-2026-48995, -50014..-50017, -50573, -55699). Explicitly permit it so the
  # config evaluates. Revisit once nixpkgs ships a patched pnpm — drop this then.
  nixpkgs.config.permittedInsecurePackages = [ "pnpm-10.29.2" ];

  # --- Compositor (Hyprland nixosModule imported via flake) ---
  # Native session launch (no UWSM): Hyprland is started directly from
  # `hyprland.desktop`. Hyprland's exec-once handshake (see
  # ./home/hyprland/default.nix) propagates session env into systemd --user
  # and activates `hyprland-session.target`, which in turn binds
  # `graphical-session.target` so DMS and other user services start.
  programs.hyprland = {
    enable = true;
    # Keep XWayland for Electron/legacy apps (Discord, Slack screen-share).
    xwayland.enable = true;
  };

  services.displayManager.defaultSession = "hyprland";

  # Hyprland links the glibc of its pinned nixpkgs; system Mesa from a newer
  # nixpkgs needs a newer glibc and fails to load inside Hyprland.
  hardware.graphics = {
    package = pkgs-hypr.mesa;
    package32 = pkgs-hypr.pkgsi686Linux.mesa;
  };

  # --- DankMaterialShell (system-wide install per upstream docs) ---
  # Provides bar, launcher, lock, idle, notifications, control center,
  # polkit agent. Quickshell configs live at /etc/xdg/quickshell/dms.
  # Feature toggles (enableSystemMonitoring, enableVPN, enableDynamicTheming,
  # enableAudioWavelength, enableCalendarEvents, enableClipboardPaste) all
  # default to true.
  programs.dank-material-shell = {
    enable = true;
    systemd.enable = true;
    # khal 0.14.1 in current nixpkgs fails to build its man output.
    enableCalendarEvents = false;
  };
  # Without a Qt platform theme, Quickshell only searches hicolor for tray icons.
  systemd.user.services.dms.environment.QS_ICON_THEME = "Papirus-Dark";

  programs.dconf.enable = true;

  # tty keymap (no X server)
  console.keyMap = "us";

  # --- Greeter ---
  # tuigreet is pinned to 0.9.1 through the `nixpkgs-tuigreet` flake input.
  # 0.11.0 cannot complete the greetd PAM conversation, which makes graphical
  # login impossible. See the input comment in flake.nix for the full trace.
  nixpkgs.overlays = [
    (_final: prev: {
      tuigreet = inputs.nixpkgs-tuigreet.legacyPackages.${prev.stdenv.hostPlatform.system}.tuigreet;
    })
  ];

  # tuigreet reads .desktop files from XDG_DATA_DIRS and execs the chosen
  # file's Exec= line. `--remember-session` makes the first pick stick on
  # subsequent logins.
  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-session";
        user = "greeter";
      };
    };
  };

  # --- Polkit auth agent ---
  # Anchored to hyprland-session.target (same rationale as
  # fix-dbus-environment in home.nix): under a native Hyprland launch,
  # graphical-session.target is reached transitively.
  systemd.user.services.hyprpolkitagent = {
    description = "Hyprpolkitagent — polkit authentication agent";
    wantedBy = [ "hyprland-session.target" ];
    wants = [ "hyprland-session.target" ];
    after = [ "hyprland-session.target" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
      Restart = "on-failure";
      RestartSec = 1;
      TimeoutStopSec = 10;
    };
  };

  # --- Power (UPower) ---
  # DMS battery widget reads state via UPower over DBus.
  services.upower.enable = true;

  # --- Bluetooth ---
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  # --- Audio (PipeWire) ---
  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;

    wireplumber = {
      enable = true;

      # WirePlumber 0.5+ SPA-JSON config; disable libcamera to avoid clashing
      # with v4l2 webcam access.
      configPackages = [
        (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/51-disable-libcamera.conf" ''
          wireplumber.profiles = {
            main = {
              monitor.libcamera = disabled
            }
          }
        '')
      ];

      # Matches the GPU port, not the monitor: another display on this port gets the name too.
      extraConfig."51-rename-monitor-sink"."monitor.alsa.rules" = [
        {
          matches = [ { "node.name" = "alsa_output.pci-0000_c4_00.1.HiFi__HDMI4__sink"; } ];
          actions.update-props = {
            "node.description" = "Odyssey G85SB";
            "node.nick" = "Odyssey G85SB";
          };
        }
      ];
    };
  };

  # --- GNOME Keyring ---
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;
  security.pam.services.login.enableGnomeKeyring = true;

  environment.systemPackages = with pkgs; [
    seahorse
    libsecret
    gcr_3
    v4l-utils
    libcamera

    # Hyprland keybind targets
    grim
    slurp
    wl-clipboard
    cliphist
    brightnessctl
    playerctl
    pamixer
    hyprshot
    satty

    # Default terminal (referenced by hyprland Super+Return)
    ghostty
    xdg-terminal-exec

    config.programs.vicinae.input-server.package
  ];

  programs.vicinae.input-server.package = inputs.vicinae.packages.${pkgs.system}.default;

  services.dbus.packages = [ pkgs.gcr_3 ];

  # --- Portals (Wayland) ---
  xdg.portal = {
    enable = true;
    # xdg-desktop-portal-hyprland is added automatically by programs.hyprland.enable.
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common = {
      default = [
        "hyprland"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = "gtk";
    };
  };
}
