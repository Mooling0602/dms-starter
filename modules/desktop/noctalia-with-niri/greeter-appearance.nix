{ config, pkgs, lib, ... }:

# System module, imported by system.nix next to greeter.nix: what the login
# screen looks like, and which of the two modes it opens in.
#
# Two gaps this closes, both consequences of dms-greeter reading a snapshot of
# state that only the logged-in desktop ever updates:
#
# 1. No palette. dms-greeter reads /var/lib/dms-greeter/colors.json and resolves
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
# The palette is derived from the two wallpapers with matugen. Both wallpapers
# are declared in modules/home/defaults/theme.nix from this repository's own
# assets, so the result is a pure function of files Nix already has: it is built
# as a store path, which means it cannot be stale. A single matugen pass cannot
# produce both halves, because the light and dark wallpapers are different
# pictures, so the palette is derived twice.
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

let
  user = config.my.username;

  # The same asset modules/home/mooling/avatar.nix installs as ~/.face.
  avatar = ../../../assets/${user}/avatar.jpg;

  # The wallpapers are installed into the home directory by
  # modules/home/defaults/theme.nix from these same asset files.
  lightWallpaper = ../../../assets/wallpaper-light-kokomi.png;
  darkWallpaper = ../../../assets/wallpaper-dark-cyrene.png;

  # dms-greeter calls getMatugenColor() for exactly these roles. Anything absent
  # falls back to the greeter's hardcoded blue, so the list is kept exact.
  roles = [
    "background"
    "on_background"
    "primary"
    "on_primary"
    "primary_container"
    "secondary"
    "surface"
    "surface_variant"
    "on_surface_variant"
    "surface_container"
    "surface_container_high"
    "surface_tint"
    "outline"
  ];

  # One half of colors.json. `mode` becomes the outer key the greeter indexes by.
  # Written with writeText rather than substituted into the build script:
  # substitute() would treat the {{ }} matugen placeholders as shell variables.
  paletteTemplate = mode:
    pkgs.writeText "dms-greeter-colors-template-${mode}.json" ''
      {
        "colors": {
          "${mode}": {
      ${lib.concatStringsSep ",\n" (
        map (role: ''        "${role}": "{{ colors.${role}.default.hex }}"'') roles
      )}
          }
        }
      }
    '';

  # matugen derives a Material 3 scheme from an image; -m selects which half of
  # the scheme to emit, and each pass is fed the wallpaper that mode displays.
  palette = pkgs.runCommand "dms-greeter-colors.json" { nativeBuildInputs = [ pkgs.matugen pkgs.jq ]; } ''
    mkdir -p work
    # matugen writes its cache under $HOME, which is /homeless-shelter in the
    # sandbox and therefore unwritable.
    export HOME=$PWD

    run() {
      mode=$1
      image=$2
      tpl=$3
      cat > "work/config-$mode.toml" <<EOF
    [config]
    version_check = false
    caching = false

    [templates.greeter]
    input_path = "$tpl"
    output_path = "$PWD/work/$mode.json"
    EOF
      # --prefer darkness is what matches the desktop: matugen and Noctalia run
      # separate Material 3 implementations, so without a shared seed strategy
      # they pick different clusters from the same image. Feeding the light
      # wallpaper with a fallback colour biased towards the character's costume
      # (under a quarter of the frame) produced a red primary where Noctalia
      # reports teal. darkness reads the backdrop, which is the bulk of both
      # wallpapers, and reproduces Noctalia's result exactly: #bcc2ff on the dark
      # image, and the same hue on the light one.
      #
      # The fallback colour stays because matugen refuses to run without a
      # preference when no terminal is attached; it is only a last resort now.
      ${lib.getExe pkgs.matugen} image "$image" -m "$mode" \
        -c "work/config-$mode.toml" \
        --prefer darkness --fallback-color "#ffbf9b"
    }

    run light ${lightWallpaper} ${paletteTemplate "light"}
    run dark ${darkWallpaper} ${paletteTemplate "dark"}

    jq -s '.[0] * .[1]' work/light.json work/dark.json > $out
  '';

  # Stamped with the shared coordinates so the login screen and Noctalia's own
  # auto schedule cross sunrise and sunset at the same moment. sed rather than
  # substitute(): the command-line form of that helper only accepts the
  # --replace-* flags, not --subst-var-by.
  solarMode = pkgs.runCommand "greeter-solar-mode" { } ''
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
      mode="$(${lib.getExe pkgs.python3} ${solarMode})"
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
  greeterSettings = pkgs.runCommand "dms-greeter-settings" { } ''
    mkdir -p $out
    cp ${pkgs.writeText "settings.json" (builtins.toJSON {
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
}
