{ config, lib, pkgs, ... }:

# Seed writable DMS settings instead of mounting them from the Nix store.
#
# DMS loads ~/.config/dms/settings.json followed by ~/.config/dms/config.d/*.json
# in lexical order, and writes a changed setting back to the highest-priority
# file that owns its key. Session state is a single writable session.json.
# Store symlinks would make the settings GUI report read-only files and fail
# to persist changes, so install ordinary copies only when none exist. After
# the first activation, DMS owns these files and GUI edits remain in place.

let
  # Substitute the home path so seeded wallpaper locations do not depend on a
  # hardcoded username.
  sessionSeed = pkgs.writeText "dms-session-seed.json" (
    builtins.replaceStrings [ "@HOME@" ] [ config.home.homeDirectory ] (
      builtins.readFile ./theme-defaults/session.json
    )
  );

  settingsTarget = "${config.xdg.configHome}/dms/config.d/00-nixos.json";
  sessionTarget = "${config.home.homeDirectory}/.local/state/dms/session.json";
in
{
  home.activation.seedDmsTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    dms_settings_seed=${lib.escapeShellArg settingsTarget}
    if [ ! -e "$dms_settings_seed" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/install -D -m 0644 ${./theme-defaults/settings.json} "$dms_settings_seed"
    fi

    dms_session_seed=${lib.escapeShellArg sessionTarget}
    if [ ! -e "$dms_session_seed" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/install -D -m 0644 ${sessionSeed} "$dms_session_seed"
    fi
  '';

  # The seed files above refer to both shared wallpapers and installed fonts;
  # keep those paths and packages coupled to this module.
  assertions = [
    {
      assertion = builtins.hasAttr ".local/share/wallpapers/wallpaper-dark.png" config.home.file;
      message = "The DMS theme seed requires modules/home/defaults/theme.nix so the shared wallpapers are installed.";
    }
  ];
}
