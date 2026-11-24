{ pkgs, osConfig, ... }:
let
  vicinae = osConfig.programs.vicinae.input-server.package;
in
{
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

  # HM's systemd hook imports the session env and starts hyprland-session.target.
  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    extraLuaFiles = {
      settings = ./settings.lua;
      binds = ./binds.lua;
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
