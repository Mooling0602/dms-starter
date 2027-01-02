{ config, lib, pkgs, ... }:

# System module, imported by system.nix: the login screen for this desktop.
#
# noctalia-greeter is a greetd greeter with its own wlroots compositor. It does
# not require niri. VMware selects dux-greeter instead because vmwgfx cannot
# import this greeter's dmabuf buffers; MAINTENANCE.md holds the evidence.
#
# getty@tty2 stays as the escape hatch: tty1 belongs to greetd, and a getty
# instance only starts when it is wanted by getty.target.

let
  user = config.my.username;

  xkb = config.services.xserver.xkb;
in
{
  config = lib.mkIf (config.my.loginManager == "noctalia-greeter") {
    provide.my.loginManagerDisplayProtocol = "wayland";
    services.displayManager.noctalia-greeter = {
      enable = true;

      # Noctalia copies wallpaper, palette, theme mode, corner radius scale, shell
      # font and monitor layout to the greeter through a constrained helper. The
      # helper refuses session commands, so listing the desktop user only grants
      # appearance and output updates without an administrator prompt.
      passwordlessSyncUsers = [ user ];

      # Open the selected compositor by default; F3 lists the other sessions.
      extraArgs = [
        "--"
        "--session"
        (if config.my.defaultCompositor == "umbriel" then "Umbriel" else "niri")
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
    home-manager.sharedModules = [ {
      programs.noctalia.settings.shell.greeter_sync.auto_sync = true;
    } ];
  };
}
