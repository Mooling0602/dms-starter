{ pkgs, ... }:

# Home Manager module for the Noctalia niri compositor.
#
# Portals for a niri session. This is the same set the DMS layer uses, since
# none of it depends on the shell: the file chooser and Settings go to KDE/GTK,
# screen capture to the GNOME backend, and InputCapture to nix-packages'
# niri-input-portal.

{
  xdg.portal = {
    config.niri = {
      # Niri implements Mutter ScreenCast, not the KWin interfaces.
      "org.freedesktop.impl.portal.ScreenCast" = [ "gnome" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "gnome" ];
      "org.freedesktop.impl.portal.RemoteDesktop" = [ "gnome" ];
      # Clipboard must use the backend that created the InputCapture session.
      "org.freedesktop.impl.portal.InputCapture" = [ "niri-input" ];
      "org.freedesktop.impl.portal.Clipboard" = [ "niri-input" ];
      "org.freedesktop.impl.portal.GlobalShortcuts" = [ "none" ];
    };
    extraPortals = [
      pkgs.niri-input-portal
      pkgs.xdg-desktop-portal-gnome
    ];
  };

  # D-Bus activation unit for the InputCapture backend. The service file in the
  # package references SystemdService=niri-input-portal.service, so a unit of
  # that name must exist; it is declared explicitly here to drop the upstream
  # ConditionEnvironment=WAYLAND_DISPLAY (when the condition is false systemd
  # silently skips the unit and D-Bus only reports the name as not activatable).
  # D-Bus starts the unit on demand, so it is not enabled and not attached to
  # any target.
  systemd.user.services.niri-input-portal = {
    Unit = {
      Description = "InputCapture portal backend for niri";
      PartOf = [ "graphical-session.target" ];
      ConditionEnvironment = "XDG_CURRENT_DESKTOP=niri";
      Requisite = [ "niri.service" ];
      After = [ "graphical-session.target" "niri.service" ];
    };
    Service = {
      Type = "dbus";
      BusName = "org.freedesktop.impl.portal.desktop.niri-input";
      ExecStart = "${pkgs.niri-input-portal}/bin/niri-input-portal";
      Restart = "on-failure";
      RestartSec = 1;
      Slice = "session.slice";
    };
  };

  # xdg-desktop-portal 1.22 may load every Settings provider referenced by
  # portal preferences. Keep GTK as the only provider until upstream fixes it.
  xdg.dataFile = {
    "xdg-desktop-portal/portals/gnome.portal".text = builtins.replaceStrings
      [ "org.freedesktop.impl.portal.Settings;" ]
      [ "" ]
      (builtins.readFile "${pkgs.xdg-desktop-portal-gnome}/share/xdg-desktop-portal/portals/gnome.portal");
  };
}
