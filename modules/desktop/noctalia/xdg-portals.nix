{ lib, osConfig, pkgs, ... }:

# Portal preferences select a single file, not an overlay on portals.conf.
# Repeat shared interfaces in each session file, but never choose a compositor
# backend in the fallback file. The active desktop, not the default, decides.
{
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.kdePackages.xdg-desktop-portal-kde ];
    config = lib.genAttrs ([ "common" ] ++ osConfig.my.compositors) (_: {
      default = [ "kde" "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "kde" ];
      "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
      "org.freedesktop.impl.portal.Secret" = [ "oo7-portal" ];
    });
  };

  # Keep GTK the only Settings provider with xdg-desktop-portal 1.22.
  xdg.dataFile."xdg-desktop-portal/portals/kde.portal".text = builtins.replaceStrings
    [ "org.freedesktop.impl.portal.Settings;" ]
    [ "" ]
    (builtins.readFile "${pkgs.kdePackages.xdg-desktop-portal-kde}/share/xdg-desktop-portal/portals/kde.portal");
}
