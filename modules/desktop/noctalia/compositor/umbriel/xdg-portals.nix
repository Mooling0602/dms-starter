{ pkgs, ... }:

# Home Manager module for the Noctalia Umbriel compositor.
#
# Portal routing for an Umbriel session. Umbriel ships its own backend,
# xdg-desktop-portal-umbriel, which implements ScreenCast, Screenshot,
# InputCapture and GlobalShortcuts and sets UseIn=umbriel. The NixOS module
# already installs it and lists it through xdg.portal.configPackages; this file
# only pins the interface routing and keeps the KDE file chooser, because the
# shell's file dialogs are KDE styled.
#
# InputCapture is the reason this desktop needs no extra backend: niri does not
# implement it (niri#823), so the niri compositor module routes the interface to
# nix-packages' niri-input-portal and ships a hand written unit for it. Umbriel
# implements InputCapture version 2 itself, including output zones and screen
# edge barriers, so the workaround and its Clipboard companion are gone. No
# backend provides the Clipboard portal here; nothing in this setup requests it
# once InputCapture comes from the compositor.
#
# RemoteDesktop is left unrouted for the same reason: its implementations need
# KWin or Mutter DBus interfaces, which do not exist in this session, and no
# configured application uses it (Deskflow and friends use InputCapture).

{
  xdg.portal = {
    enable = true;
    config = {
      common = {
        default = [
          "kde"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [ "kde" ];
        "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "umbriel" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "umbriel" ];
        "org.freedesktop.impl.portal.InputCapture" = [ "umbriel" ];
        "org.freedesktop.impl.portal.GlobalShortcuts" = [ "umbriel" ];
      };
      umbriel = {
        default = [
          "kde"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [ "kde" ];
        "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "umbriel" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "umbriel" ];
        "org.freedesktop.impl.portal.InputCapture" = [ "umbriel" ];
        "org.freedesktop.impl.portal.GlobalShortcuts" = [ "umbriel" ];
      };
    };
    extraPortals = [
      pkgs.kdePackages.xdg-desktop-portal-kde
    ];
  };

  # xdg-desktop-portal 1.22 may load every Settings provider referenced by
  # portal preferences. Keep GTK as the only provider until upstream fixes it.
  xdg.dataFile."xdg-desktop-portal/portals/kde.portal".text = builtins.replaceStrings
    [ "org.freedesktop.impl.portal.Settings;" ]
    [ "" ]
    (builtins.readFile "${pkgs.kdePackages.xdg-desktop-portal-kde}/share/xdg-desktop-portal/portals/kde.portal");
}
