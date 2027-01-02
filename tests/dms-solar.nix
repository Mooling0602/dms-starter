# nix build --offline --no-link --impure --file tests/dms-solar.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.nixosConfigurations.vmware) pkgs;
  activation = latitude: longitude: (import ../modules/desktop/dms/theme.nix {
    inherit pkgs;
    lib = pkgs.lib // { hm = flake.inputs.home-manager.lib.hm; };
    solarLocation = { inherit latitude longitude; };
    config.home.homeDirectory = "/home/tester";
    config.xdg.stateHome = "state";
  }).home.activation.seedDmsSession.data;
in
pkgs.runCommand "dms-solar" { nativeBuildInputs = [ pkgs.jq ]; } ''
  set -euo pipefail
  run() { if [[ -z "''${DRY_RUN:-}" ]]; then "$@"; fi; }
  activate() { ${activation 25.0 115.0} }
  unlocated() { ${activation null null} }
  session=state/dms/session.json
  DRY_RUN=1 activate
  test ! -e "$session"
  activate
  jq -e '.themeModeAutoEnabled and .themeModeAutoMode == "location" and
    .nightModeUseIPLocation == false and .latitude == 25 and .longitude == 115 and
    .perModeWallpaper and .wallpaperPathLight == "/home/tester/.local/share/wallpapers/wallpaper-light.png"' "$session"
  test "$(stat -c %a "$session")" = 600
  mv "$session" fresh
  unlocated
  jq -e '(.isLightMode == false) and (has("latitude") or has("themeModeAutoEnabled") | not)' "$session"
  echo '{"themeModeAutoEnabled":true,"themeModeAutoMode":"location","wallpaperPath":"custom","dockPins":["app"]}' > old
  cp old "$session"
  DRY_RUN=1 activate
  unlocated
  cmp old "$session"
  activate
  jq -e --slurpfile old old '. == ($old[0] + {latitude:25,longitude:115})' "$session"
  for change in '.' '.latitude=10' '.longitude=20' '.themeModeAutoEnabled=false' '.themeModeAutoMode="time"' '.nightModeUseIPLocation=true'; do
    jq "$change" old > "$session"
    if [[ $change == . ]]; then activate; fi
    cp "$session" expected
    activate
    cmp expected "$session"
  done
  echo '{' > "$session"
  activate
  grep -Fx '{' "$session"
  ln -sfn "$PWD/old" "$session"
  activate
  test -L "$session"
  jq -e 'has("latitude") | not' old
  touch "$out"
''
