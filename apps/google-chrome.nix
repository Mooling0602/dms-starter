{ pkgs, ... }:

let
  chrome = [ "com.google.Chrome.desktop" ];
  # Chrome's desktop entry already lists HTTP and HTTPS, but not these schemes.
  extraSchemes = {
    "x-scheme-handler/about" = chrome;
    "x-scheme-handler/unknown" = chrome;
  };
in
{
  home.packages = [
    # On Linux Chrome picks its keyring backend from XDG_CURRENT_DESKTOP: KDE
    # goes to KWallet's "Chrome Keys/Chrome Safe Storage", everything else
    # (niri falls into DESKTOP_ENVIRONMENT_OTHER) goes to libsecret's "Chrome
    # Safe Storage". The two backends generate independent random keys yet both
    # use the v11 prefix, so after switching desktops the same profile reads
    # the other key, cannot decrypt account tokens and asks for a re-login.
    # Pinning libsecret makes both desktops share one key (the Secret Service
    # store is provided on every desktop by modules/system/keyring.nix). See
    # MAINTENANCE.md.
    (pkgs.google-chrome.override {
      commandLineArgs = "--password-store=gnome-libsecret";
    })
  ];

  xdg.mimeApps = {
    associations.added = extraSchemes;
    defaultApplications = extraSchemes // {
      "x-scheme-handler/http" = chrome;
      "x-scheme-handler/https" = chrome;
    };
  };
}
