# The Umbriel backend implements InputCapture directly. Do not let Clipboard
# or RemoteDesktop fall through to a backend requiring Niri, Mutter or KWin.
{
  xdg.portal.config.umbriel = {
    "org.freedesktop.impl.portal.ScreenCast" = [ "umbriel" ];
    "org.freedesktop.impl.portal.Screenshot" = [ "umbriel" ];
    "org.freedesktop.impl.portal.InputCapture" = [ "umbriel" ];
    "org.freedesktop.impl.portal.GlobalShortcuts" = [ "umbriel" ];
    "org.freedesktop.impl.portal.Clipboard" = [ "none" ];
    "org.freedesktop.impl.portal.RemoteDesktop" = [ "none" ];
  };
}
