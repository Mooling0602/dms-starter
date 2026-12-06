{ config, lib, pkgs, ... }:

# System module, imported by system.nix: the login screen for this desktop.
#
# noctalia-greeter is a greetd greeter that starts its own wlroots compositor,
# so the login screen no longer needs a nested niri session and this layer does
# not enable programs.niri. The sibling noctalia-with-niri layer keeps
# dux-greeter because VMware's vmwgfx cannot import the wlroots greeter dmabuf
# buffers; MAINTENANCE.md holds that evidence. This laptop drives the panel
# through i915, where the compositor starts normally.
#
# getty@tty2 stays as the escape hatch: tty1 belongs to greetd, and a getty
# instance only starts when it is wanted by getty.target.

let
  user = config.my.username;

  xkb = config.services.xserver.xkb;
in
{
  services.displayManager.noctalia-greeter = {
    enable = true;

    # Noctalia copies wallpaper, palette, theme mode, corner radius scale, shell
    # font and monitor layout to the greeter through a constrained helper. The
    # helper refuses session commands, so listing the desktop user only grants
    # appearance and output updates without an administrator prompt.
    passwordlessSyncUsers = [ user ];

    # Open the Umbriel session by default; F3 still lists every other session.
    extraArgs = [
      "--"
      "--session"
      "Umbriel"
    ];

    # Match the pointer and keyboard of the desktop session.
    cursorTheme = {
      package = pkgs.kdePackages.breeze;
      name = "breeze_cursors";
    };

    settings = {
      cursor.size = 24;
      keyboard = { layout = xkb.layout; } // lib.optionalAttrs (xkb.variant != "") { variant = xkb.variant; };
    };
  };

  systemd.services."getty@tty2" = {
    enable = true;
    wantedBy = [ "getty.target" ];
  };
}
