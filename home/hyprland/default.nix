{ pkgs, osConfig, ... }:
let
  vicinae = osConfig.programs.vicinae.input-server.package;
in
{
  imports = [ ./binds.nix ];

  # The xdg-desktop-portal frontend searches ONLY the home-manager profile
  # (home-manager's xdg.portal module pins NIX_XDG_DESKTOP_PORTAL_DIR to
  # ${profile}/share/xdg-desktop-portal/portals). The hyprland backend lands
  # there automatically, but the gtk backend does NOT unless it's listed in
  # *this* (home-manager) extraPortals — adding it via the NixOS-level
  # xdg.portal.extraPortals only installs it into the system profile, which
  # the frontend never reads. Without gtk here, the OpenURI/FileChooser/
  # Settings portal interfaces are missing, which breaks the flatpak Slack
  # `slack://` browser-login handoff.
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

  wayland.windowManager.hyprland = {
    enable = true;

    settings = {
      # Multi-monitor setup ported verbatim from ~/.config/hypr/monitors.conf.
      # Inactive monitors are silently ignored when not connected.
      env = [
        "GDK_SCALE,2"
      ];

      monitor = [
        "eDP-1, 2880x1800@120.00Hz, auto-left, 1.6"
        "DP-9,  1920x1080@144Hz,    auto,      auto"
        "DP-2,  1920x1080,          auto-right, auto"
      ];

      # Input — kb_variant=mac, Compose on Caps Lock, natural scroll, two-finger
      # right-click, slower trackpad scrolling. Ported from ~/.config/hypr/input.conf.
      input = {
        kb_layout = "us";
        kb_variant = "mac";
        kb_options = "compose:caps";
        repeat_rate = 40;
        repeat_delay = 600;
        numlock_by_default = true;
        touchpad = {
          natural_scroll = true;
          clickfinger_behavior = true;
          scroll_factor = 0.4;
        };
      };

      # Three-finger horizontal swipe → workspace
      gesture = [ "3, horizontal, workspace" ];

      general = {
        gaps_in = 4;
        gaps_out = 8;
        border_size = 2;
        layout = "dwindle";
      };

      decoration = {
        rounding = 8;
      };

      # Window group (tabbed) UI. Stock defaults are nearly invisible, so style
      # the groupbar as a flat title-bar strip: solid fills, no gradients, no
      # rounding. Catppuccin Macchiato palette to match the rest of the desktop.
      group = {
        "col.border_active" = "rgb(8aadf4)"; # Blue
        "col.border_inactive" = "rgb(494d64)"; # Surface 1

        groupbar = {
          enabled = true;
          font_family = "JetBrainsMono Nerd Font";
          font_size = 11;
          height = 18;
          indicator_height = 3;

          # Solid, rounded tabs. gradients must be on for the colored fill to
          # render at all — a single solid color per state keeps it flat-looking
          # while giving text a readable opaque background.
          gradients = true;
          rounding = 8;
          gradient_rounding = 8;

          text_color = "rgb(cad3f5)"; # Text
          "col.active" = "rgb(8aadf4)"; # Blue
          "col.inactive" = "rgb(363a4f)"; # Surface 0
        };
      };

      misc = {
        disable_hyprland_logo = true;
        disable_splash_rendering = true;
        # Let a restarted lock client (DMS/quickshell) take over a session
        # lock whose original client died, instead of getting stuck on
        # Hyprland's red failsafe screen. Recover with `dms ipc call lock lock`.
        allow_session_lock_restore = true;
      };

      # Without UWSM, Hyprland is responsible for propagating session env to
      # the systemd user manager and starting hyprland-session.target — which
      # in turn binds graphical-session.target so DMS, fix-dbus-environment,
      # hyprpolkitagent and vicinae all activate.
      #
      # vicinae is deliberately NOT started here as an exec-once child.
      # Hyprland is launched by greetd with a minimal environment, so any
      # exec-once child inherits a PATH/XDG_DATA_DIRS that lacks the flatpak
      # exports and the `flatpak` binary — which broke launching flatpak apps
      # from vicinae (DMS worked because it runs as a systemd user service and
      # inherits the enriched systemd --user env). vicinae now runs as a
      # systemd user service too (see systemd.user.services.vicinae below).
      exec-once = [
        "dbus-update-activation-environment --systemd WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP"
        "systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP"
        "systemctl --user start hyprland-session.target"
      ];
    };
  };

  # Run vicinae as a systemd user service (mirrors fix-dbus-environment /
  # hyprpolkitagent) rather than a Hyprland exec-once child. This way it
  # inherits the full systemd --user environment — flatpak exports on
  # XDG_DATA_DIRS and the `flatpak` binary on PATH — so flatpak apps launch.
  # Ordered after fix-dbus-environment so PATH/XDG_DATA_DIRS are synced into
  # the dbus activation environment first.
  systemd.user.services.vicinae = {
    Unit = {
      Description = "Vicinae launcher daemon";
      After = [ "hyprland-session.target" "fix-dbus-environment.service" ];
      PartOf = [ "hyprland-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${vicinae}/bin/vicinae server";
      Restart = "on-failure";
      RestartSec = 1;
    };
    Install = {
      WantedBy = [ "hyprland-session.target" ];
    };
  };
}
