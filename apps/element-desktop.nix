{ pkgs, ... }:

{
  home.packages = [
    # Electron picks its Linux keyring backend from the desktop environment:
    # niri falls into DESKTOP_ENVIRONMENT_OTHER, so Chromium finds no backend
    # name and safeStorage reports basic_text. Element 1.12.x then refuses to
    # open its database with "System unsupported" and only offers plaintext
    # storage. Pinning libsecret makes it use the Secret Service store, which
    # modules/system/keyring.nix provides on every desktop. See MAINTENANCE.md.
    (pkgs.element-desktop.override {
      commandLineArgs = "--password-store=gnome-libsecret";
    })
  ];
}
