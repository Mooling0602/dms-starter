{ config, pkgs, lib, ... }:

# System module, imported by system.nix next to greeter.nix: what the login
# screen looks like, and which of the two modes it opens in.
#
# Two gaps this closes, both consequences of dux-greeter reading a snapshot of
# state that only the logged-in desktop ever updates:
#
# 1. No palette. dux-greeter reads /var/lib/dms-greeter/colors.json and resolves
#    colors[isLightMode ? "light" : "dark"]; nothing in this configuration
#    produced that file, so the login screen fell back to its hardcoded blue.
#
# 2. Wrong mode. isLightMode and wallpaperPath come from session.json, which
#    Noctalia writes while the user is logged in. The greeter runs before that,
#    so after a shutdown and a boot at another time of day it still shows the
#    last session: log in during the day, shut down, boot at night, and the login
#    screen comes back in its light appearance. The greeter has no clock-based
#    fallback of its own; it reads isLightMode verbatim.
#
# The palette comes from Noctalia's own generator, run on each wallpaper. Both
# wallpapers are declared in modules/home/defaults/theme.nix from this
# repository's own assets, so the result is a pure function of files Nix
# already has: it is built as a store path, which means it cannot be stale. A
# single pass cannot produce both halves, because the light and dark wallpapers
# are different pictures, so the palette is generated twice.
#
# Using the same implementation as the desktop is the point: matugen and
# Noctalia run separate Material 3 generators, and on the light wallpaper they
# pick different clusters. Feeding matugen the light image with --prefer
# darkness happened to reproduce Noctalia's dark result (#bcc2ff) but still
# reported #006a65 where Noctalia renders #276561, which left the light login
# screen with a visibly different accent from the desktop.
#
# The mode depends on the clock, so it cannot be built; a oneshot service runs
# before greetd and rewrites the fields the greeter reads. It edits the *source*
# session.json, not /var/lib/dms-greeter/session.json: greetd's preStart copies
# the home file over the greeter one on every boot, so an edit there would only
# survive until the next start.
#
# That source file belongs to DankMaterialShell, which this desktop never runs.
# A machine that was never set up under DMS, in particular a fresh install where
# only this repository was restored, has no session.json at all, and the greeter
# then shows no background: it reads wallpaperPath from that file alone. The
# service therefore seeds the file when it is missing instead of skipping; the
# palette half above does not depend on it.
#
# The same applies to the rest of the lock screen, which the greeter renders from
# a widget list in its settings.json: the shipped default has the power widget
# disabled, so the login screen offers no way to shut down. The module declares
# that list with the power widget enabled, and puts the account picture where the
# greeter looks for it, since it runs as dms-greeter and cannot read a 0700 home.
#
# settings.json also has to name the theme, which is the part that is easy to
# miss: the greeter only loads colors.json while currentThemeName is "dynamic"
# (Theme.qml returns early otherwise), and the spec default is the stock
# "purple" theme. A correct palette on disk with no such key looks exactly like
# a palette that is being ignored, because the widgets keep their M3 baseline
# purple.

let
  user = config.my.username;

  # The same asset modules/home/mooling/avatar.nix installs as ~/.face.
  avatar = ../../../../../assets/${user}/avatar.jpg;

  # The wallpapers are installed into the home directory by
  # modules/home/defaults/theme.nix from these same asset files.
  lightWallpaper = ../../../../../assets/wallpaper-light-kokomi.png;
  darkWallpaper = ../../../../../assets/wallpaper-dark-cyrene.png;

  # The scheme has to be the one the desktop generates its own palette with, so
  # it is read back from the settings declared by this layer instead of being
  # repeated here.
  scheme = config.home-manager.users.${user}.programs.noctalia.settings.theme.wallpaper_scheme;

  # One half of colors.json: whatever Noctalia's generator emits for that mode.
  # It already covers every role the greeter reads, so nothing is filtered out
  # here: a dropped role would silently fall back to the greeter's own default.
  paletteFor =
    mode: image: variant:
    pkgs.runCommand "dux-greeter-palette-${mode}.json" { } ''
      ${lib.getExe pkgs.noctalia} theme ${image} --scheme ${scheme} ${variant} -o $out
    '';

  palette = pkgs.runCommand "dux-greeter-colors.json" { nativeBuildInputs = [ pkgs.jq ]; } ''
    jq -n --slurpfile light ${paletteFor "light" lightWallpaper "--light"} \
          --slurpfile dark ${paletteFor "dark" darkWallpaper "--dark"} \
      '{colors: {light: $light[0], dark: $dark[0]}}' > $out
  '';

  # Stamped with the shared coordinates so the login screen and Noctalia's own
  # auto schedule cross sunrise and sunset at the same moment. sed rather than
  # substitute(): the command-line form of that helper only accepts the
  # --replace-* flags, not --subst-var-by.
  hasLocation = config.my.solarLocation.latitude != null && config.my.solarLocation.longitude != null;
  solarMode = if !hasLocation then pkgs.writeShellScript "greeter-default-mode" ''
    echo dark
  '' else pkgs.runCommand "greeter-solar-mode" { } ''
    sed -e 's|@LAT@|${toString config.my.solarLocation.latitude}|' \
        -e 's|@LON@|${toString config.my.solarLocation.longitude}|' \
      ${./solarmode.py.in} > solarmode.py
    # Fails the build rather than shipping a script that cannot start.
    ${lib.getExe pkgs.python3} -c 'import ast, sys; ast.parse(open("solarmode.py").read())'
    install -m 0755 solarmode.py $out
  '';

  syncMode = pkgs.writeShellApplication {
    name = "greeter-sync-mode";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      set -eu

      session="''${HOME:-/home/${user}}/.local/state/DankMaterialShell/session.json"

      # Use the store interpreter: system services do not inherit a user PATH.
      mode="$(${if hasLocation then "${lib.getExe pkgs.python3} ${solarMode}" else "${solarMode}"})"
      case "$mode" in
        light)
          light=true
          wallpaper="''${HOME:-/home/${user}}/.local/share/wallpapers/wallpaper-light.png"
          ;;
        dark)
          light=false
          wallpaper="''${HOME:-/home/${user}}/.local/share/wallpapers/wallpaper-dark.png"
          ;;
        *)
          printf 'Unexpected solar mode: %s\n' "$mode" >&2
          exit 1
          ;;
      esac
      [ -f "$wallpaper" ] || exit 0

      # wallpaperPath is the only field the greeter reads for the background: it
      # ignores wallpaperPathLight and wallpaperPathDark when choosing what to
      # show. Both are rewritten anyway so the file cannot end up describing a
      # light palette over a dark wallpaper if anything later reads them.
      #
      # A missing file counts as an empty object, so the first boot of a new
      # machine gets a wallpaper instead of none. The directory is created for
      # the same reason. Nothing else in the file is invented: DMS-only keys stay
      # absent and the greeter keeps its own defaults for them.
      if [ -f "$session" ]; then
        current=$(cat "$session")
      else
        current='{}'
      fi

      updated=$(printf '%s' "$current" | jq --arg wp "$wallpaper" --argjson light "$light" \
        '.isLightMode = $light | .wallpaperPath = $wp')

      if [ "$updated" != "$current" ]; then
        mkdir -p "$(dirname "$session")"
        printf '%s\n' "$updated" > "$session.tmp"
        mv "$session.tmp" "$session"
      fi
    '';
  };

  # The login screen is the DMS lock screen, and its widget list comes from
  # settings.json in the greeter's cache directory. With no such file the
  # greeter uses its shipped default, where the power widget is disabled: the
  # login screen then offers no way to shut down or reboot, which matters when
  # the desktop is the thing that failed to start.
  #
  # The list below is that shipped default, limited to the widget types the
  # greeter itself renders, with the power widget enabled. Only the keys that
  # differ from the greeter's own fallbacks are spelled out.
  widget = id: widgetType: enabled: extra: {
    inherit id widgetType enabled;
    config = {
      displayPreferences = [ "all" ];
      syncPositionAcrossScreens = true;
    } // extra;
  };

  # greetd's preStart copies each entry of configFiles with `cp <path> .`, which
  # keeps the base name, so the file has to be called settings.json in the store
  # itself. writeText names the whole store path after the file, hence the extra
  # directory around it.
  greeterSettings = pkgs.runCommand "dux-greeter-settings" { } ''
    mkdir -p $out
    cp ${pkgs.writeText "settings.json" (builtins.toJSON {
      # colors.json is only read while the theme is "dynamic"; the spec default
      # is the stock "purple" theme, which is what the login screen showed even
      # with a correct palette on disk.
      currentThemeName = "dynamic";

      greeterWidgetInstances = [
        (widget "lock_clock" "desktopClock" true {
          style = "expressive";
          transparency = 0;
          weight = 0;
          twoTone = true;
          showDate = false;
          showDigitalSeconds = false;
          showAnalogNumbers = false;
          showAnalogSeconds = true;
          autoPosition = true;
          colorMode = "default";
          customColor = "#ffffff";
        })
        (widget "lock_auth" "lockAuth" true {
          style = "expressive";
          profileVisibility = "always";
          passwordVisibility = "always";
        })
        (widget "lock_status" "lockStatus" true {
          showMediaPlayer = true;
          showWeather = true;
          background = false;
        })
        (widget "lock_power" "lockPower" true {
          shape = "round";
        })
        (widget "greeter_session" "greeterSession" true { })
      ];
    })} $out/settings.json
  '';
in
{
  config = lib.mkIf (config.my.noctalia.loginManager == "dux-greeter") {
    # greetd's preStart copies ~/.cache/DankMaterialShell/dms-colors.json into its
    # own directory and renames it to colors.json, so the file has to exist in the
    # home directory. Linking it at the store path keeps a single source of truth
    # and never needs a sync step of its own.
    systemd.tmpfiles.rules = [
      "d /home/${user}/.cache/DankMaterialShell 0755 ${user} users -"
      "L+ /home/${user}/.cache/DankMaterialShell/dms-colors.json - - - - ${palette}"

      # The greeter resolves the account picture from its own cache before
      # AccountsService and ~/.face, and it runs as dms-greeter, which cannot
      # traverse this 0700 home. Copy the declared avatar into that cache, or the
      # login screen is the one place the avatar goes missing.
      #
      # The argument is the asset file rather than the ~/.face link: tmpfiles
      # copies a symlink as a symlink, which would pin the store path of the
      # avatar that happened to be current at boot.
      "d /var/lib/dms-greeter/users 0755 dms-greeter dms-greeter -"
      "d /var/lib/dms-greeter/users/${user} 0755 dms-greeter dms-greeter -"
      "r /var/lib/dms-greeter/users/${user}/profile.jpg"
      "C+ /var/lib/dms-greeter/users/${user}/profile.jpg 0644 dms-greeter dms-greeter - ${avatar}"
    ];

    # greetd's preStart copies every entry into the cache directory, keeping the
    # base name, which is how settings.json reaches the greeter. Files listed in
    # configHome are copied after these, so a real DMS settings.json in the home
    # directory still wins if one ever appears.
    services.displayManager.dux-greeter.configFiles = [ "${greeterSettings}/settings.json" ];

    # Ordered before greetd so the corrected session.json is the one preStart
    # copies: the mode is then right on the first login screen of the boot, not one
    # login behind.
    systemd.services.greetd-sync-mode = {
      description = "Set the greeter's light or dark appearance from the current sun position";
      wantedBy = [ "greetd.service" ];
      before = [ "greetd.service" ];
      # The file being rewritten lives in the desktop user's home, so this runs as
      # that user; greetd's preStart runs as root and only reads it.
      serviceConfig = {
        Type = "oneshot";
        User = user;
        ExecStart = "${syncMode}/bin/greeter-sync-mode";
      };
    };
  };
}
