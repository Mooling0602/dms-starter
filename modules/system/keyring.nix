{ config, lib, ... }:

# oo7 implements the Secret Service D-Bus API in place of gnome-keyring. The
# nixpkgs module wires up what gnome-keyring's module used to: the setcap
# daemon, its systemd user unit (Type=dbus, BusName=org.freedesktop.secrets),
# PAM unlocking through `security.pam.services.login.oo7` (greetd's PAM stack
# includes `login`, so the greeter unlocks it too), and the
# xdg-desktop-portal Secret backend.
#
# Two nixpkgs defaults have to be undone for that to work: `programs.niri`
# turns gnome-keyring back on (`lib.mkDefault true`) and points the niri Secret
# portal at it. Both daemons claim org.freedesktop.secrets, so leaving either
# in place gives a keyring that never unlocks, or a portal pointing at a
# backend that is no longer installed.
{
  config = lib.mkIf (!config.my.noDisplay) {
    services.oo7.enable = true;

    services.gnome.gnome-keyring.enable = false;

    xdg.portal.config = {
      common."org.freedesktop.impl.portal.Secret" = [ "oo7-portal" ];
      niri."org.freedesktop.impl.portal.Secret" = lib.mkForce [ "oo7-portal" ];
    };
  };
}
