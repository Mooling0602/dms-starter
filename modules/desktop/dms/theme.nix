{ config, lib, pkgs, solarLocation, ... }:

let
  # ThemeAutoService treats either zero coordinate as unset.
  inherit (solarLocation) latitude longitude;
  hasLocation = latitude != null && longitude != null
    && latitude != 0.0 && longitude != 0.0
    && latitude >= -90 && latitude <= 90 && longitude >= -180 && longitude <= 180;
  defaults = builtins.fromJSON (
    builtins.replaceStrings [ "@HOME@" ] [ config.home.homeDirectory ] (
      builtins.readFile ./theme-defaults/session.json
    )
  );
  sessionSeed = pkgs.writeText "dms-session-seed.json" (builtins.toJSON (
    defaults // lib.optionalAttrs hasLocation {
      inherit latitude longitude;
      themeModeAutoEnabled = true;
      themeModeAutoMode = "location";
      nightModeUseIPLocation = false;
    }
  ));
  sessionTarget = "${config.xdg.stateHome}/dms/session.json";
in
{
  programs.dank-material-shell.settings = builtins.fromJSON (
    builtins.readFile ./theme-defaults/settings.json
  );

  # The upstream session option would make wallpaper and mode changes read-only.
  # Leave existing choices to DMS. Only repair an already enabled location
  # schedule that has neither coordinates nor IP location.
  home.activation.seedDmsSession = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    dms_session_seed=${lib.escapeShellArg sessionTarget}
    if [ ! -e "$dms_session_seed" ] && [ ! -L "$dms_session_seed" ]; then
      run ${pkgs.coreutils}/bin/install -D -m 0600 ${sessionSeed} "$dms_session_seed"
    ${lib.optionalString hasLocation ''
    elif [ -f "$dms_session_seed" ] && [ ! -L "$dms_session_seed" ]; then
      run ${pkgs.python3}/bin/python3 -I ${./fill-solar-location.py} ${sessionSeed} "$dms_session_seed"
    ''}
    fi
  '';

  assertions = [
    {
      assertion = lib.all (mode: builtins.hasAttr ".local/share/wallpapers/wallpaper-${mode}.png" config.home.file) [ "dark" "light" ];
      message = "The DMS session seed requires both shared wallpapers from modules/home/defaults/theme.nix.";
    }
  ];
}
