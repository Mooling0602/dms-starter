# nix build --offline --no-link --impure --file tests/qt6ct-handoff.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.inputs) home-manager dms;
  inherit (flake.nixosConfigurations.vmware) pkgs;
  inherit (pkgs) lib;

  # Exercise the pinned link checker, cleanup and linker in their actual DAG
  # order without activating unrelated modules or touching the caller's home.
  profile = managed: (home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ../modules/desktop/qt6ct-handoff.nix
      {
        home.username = "tester";
        home.homeDirectory = "/home/tester";
        home.stateVersion = "27.05";
        qt.enable = true;
        qt.qt6ctSettings = lib.mkIf managed { Appearance.icon_theme = "Tela"; };
        xdg.configFile."unrelated.conf".text = "unrelated";
      }
    ];
  }).config;
  noctalia = profile true;
  writable = profile false;
  steps = h:
    let
      ordered = (home-manager.lib.hm.dag.topoSort h.home.activation).result;
      wanted = [ "checkLinkTargets" "saveWritableQt6ct" "linkGeneration" "restoreWritableQt6ct" ];
    in
    assert h.home.fileActivator == "legacy";
    lib.concatMapStringsSep "\n" (step:
      builtins.replaceStrings [ h.home.homeDirectory ] [ "$HOME" ] step.data
    ) (lib.filter (step: builtins.elem step.name wanted) ordered);
in
pkgs.runCommand "qt6ct-handoff" { } ''
  set -eo pipefail
  export HOME="$TMPDIR/test home" HOME_MANAGER_BACKUP_EXT=backup
  export VERBOSE_ARG=""
  _i() { :; }
  run() { if [[ -z "''${DRY_RUN:-}" ]]; then "$@"; fi; }
  mkdir -p "$HOME" noctalia dms bin
  ln -s ${noctalia.home-files} noctalia/home-files
  ln -s ${writable.home-files} dms/home-files
  to_noctalia() (
    oldGenPath=$1 newGenPath=noctalia
    ${steps noctalia}
  )
  to_dms() (
    oldGenPath=$1 newGenPath=dms
    ${steps writable}
  )

  file="$HOME/.config/qt6ct/qt6ct.conf"
  # The seed is built for the profile's dataHome, not the sandbox HOME.
  DRY_RUN=1 to_dms dms
  test ! -e "$HOME/.config/qt6ct"
  to_dms dms
  test -f "$file" && test -w "$file"
  test ! -L "$file"
  grep -Fx '[Appearance]' "$file"
  grep -Fx 'custom_palette=true' "$file"
  grep -Fx 'color_scheme_path=${writable.xdg.dataHome}/color-schemes/DankMatugen.colors' "$file"
  echo 'icon_theme=UserChoice' >> "$file"
  cp "$file" original
  to_dms dms
  cmp original "$file"
  mv "$file" initial
  ln -s missing "$file.writable"
  to_dms dms
  test ! -e "$file"
  test "$(readlink "$file.writable")" = missing
  mv "$file.writable" "$file"
  to_dms dms
  test "$(readlink "$file")" = missing
  mv "$file" rejected-dms-link

  echo historical > "$file.backup"
  to_noctalia dms
  test -L "$file"
  to_noctalia noctalia
  to_dms noctalia
  test ! -L "$file"
  test -w "$file"
  grep -Fx 'custom_palette=true' "$file"
  grep -qx historical "$file.backup"

  # The upstream script checks for the executable but does not launch it.
  ln -s ${pkgs.coreutils}/bin/true bin/qt6ct
  export PATH="$PWD/bin:$PATH"
  mkdir -p "$HOME/.local/share/color-schemes"
  touch "$HOME/.local/share/color-schemes/DankMatugen.colors"
  for mode in dark light dark; do
    sed -i '/^icon_theme=/d' "$file"
    printf 'icon_theme=Tela-%s\n' "$mode" >> "$file"
    bash ${dms}/quickshell/scripts/qt.sh "$HOME/.config"
    grep -Fx "color_scheme_path=$HOME/.local/share/color-schemes/DankMatugen.colors" "$file"
    grep -Fx "icon_theme=Tela-$mode" "$file"
    cp "$file" expected
    DRY_RUN=1 to_noctalia dms
    cmp expected "$file"
    test ! -e "$file.writable"
    to_noctalia dms
    test -L "$file"
    grep -q 'icon_theme=Tela$' "$file"
    cmp expected "$file.writable"
    to_dms noctalia
    to_dms dms
    test ! -L "$file"
    cmp expected "$file"
    grep -qx historical "$file.backup"
  done

  # Do not follow an unexpected link or discard an existing regular copy.
  ln -s missing "$file.writable"
  if to_noctalia dms; then exit 1; fi
  cmp expected "$file"
  test "$(readlink "$file.writable")" = missing
  mv "$file.writable" rejected-link
  echo previous > "$file.writable"
  to_dms dms
  cmp expected "$file"
  to_noctalia dms
  grep -qx previous "$file.writable.~1~"
  cmp expected "$file.writable"
  ln -sfn missing "$file"
  if to_noctalia noctalia; then exit 1; fi
  test "$(readlink "$file")" = missing
  grep -qx historical "$file.backup"

  # An unrelated collision must still abort before the writable file moves.
  mv -T expected "$file"
  other="$HOME/.config/unrelated.conf"
  echo local > local.conf
  mv -T local.conf "$other"
  echo older > "$other.backup"
  if to_noctalia dms; then exit 1; fi
  grep -qx local "$other"
  grep -qx older "$other.backup"
  test ! -L "$file"
  cmp "$file" "$file.writable"
  touch "$out"
''
