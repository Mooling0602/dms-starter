{ config, lib, niriOutputFile, pkgs, ... }:

# Home Manager module for the Noctalia niri compositor.
#
# Declarative niri session config at niri's default configuration path.

let
  # The look declared by this desktop (see ../../shell.nix). Read back through
  # config so the palette check below follows the settings instead of repeating
  # them, and so a wallpaper or scheme change re-runs the check.
  settings = config.programs.noctalia.settings;

  # niri-config.kdl is real KDL, validated below; the placeholders keep user or
  # store paths out of the file itself.
  substituted = builtins.replaceStrings
    [ "@REGION_RECORD@" "@NIRI_INPUT_PORTAL@" "@XRDB@" ]
    [
      "${config.home.homeDirectory}/.local/bin/region-record"
      "${pkgs.niri-input-portal}/bin/niri-input-portal"
      "${pkgs.xrdb}/bin/xrdb"
    ]
    (builtins.readFile ./niri-config.kdl);

  generated = pkgs.writeText "niri-noctalia-config.kdl" substituted;

  # The palette payload is a Noctalia template: it only becomes valid KDL once
  # the placeholder colors are substituted. Render it here the way the shell
  # does, from the wallpaper declared in the settings, so what gets validated is
  # a real rendering rather than the raw template. The colors are only a stand-in
  # for the ones the session finally picks: the point of the check is that every
  # placeholder resolves and the result parses as KDL. If one does not, the
  # engine writes nothing at all and the session silently keeps the stock
  # colors, with no error anywhere the user would look.
  palette = pkgs.runCommand "niri-noctalia-palette.kdl" {
    nativeBuildInputs = [ pkgs.noctalia ];
  } ''
    noctalia theme ${../../../../../assets/wallpaper-dark-cyrene.png} \
      --scheme ${settings.theme.wallpaper_scheme} \
      ${if settings.theme.mode == "light" then "--light" else "--dark"} \
      -r ${./niri-palette.kdl}:$out
  '';

  # Catch syntax errors at build time instead of at the next login. Everything is
  # staged in one scratch directory: a relative include resolves against the
  # directory of the path niri was handed (proven with symlink probes), which is
  # where both files sit at runtime, so the check exercises the real include
  # lines instead of a rewritten copy. A palette that fails to parse, or any
  # other KDL error, makes niri exit nonzero and fails the build.
  #
  # The staged noctalia.kdl is the rendered palette above, and its name has to
  # stay in sync with the output_path declared in home.nix. A missing optional
  # include only warns and still exits 0, so the warning is asserted away: with
  # every file staged, any "optional include not found" means the include names
  # drifted apart, and at runtime that would silently leave niri on stock colors,
  # or on the settings this file happens to override.
  #
  # The seeded custom.kdl is staged as it ships. That resolves its optional
  # include and, more usefully, validates the template itself: comment-only is
  # valid KDL, but an example that was uncommented by mistake, or a brace left on
  # the same line as its content, fails the build here instead of the session.
  checked = pkgs.runCommand "niri-noctalia-config.kdl" { nativeBuildInputs = [ pkgs.niri ]; } ''
    mkdir check
    cp ${generated} check/config.kdl
    cp ${palette} check/noctalia.kdl
    cp ${./niri-custom-default.kdl} check/custom.kdl
    cp ${niriOutputFile} check/outputs.kdl
    touch check/host.kdl
    if ! niri validate -c "$(pwd)/check/config.kdl" > validate.log 2>&1; then
      cat validate.log >&2
      exit 1
    fi
    if grep -q "optional include not found" validate.log; then
      echo "error: an include stayed unresolved although every file was staged" >&2
      cat validate.log >&2
      exit 1
    fi
    cp ${generated} $out
  '';
in
{
  xdg.configFile = {
    "niri/config.kdl".source = checked;
    "niri/outputs.kdl".source = niriOutputFile;

    # Included after outputs.kdl, so hosts/<host>/desktop/<name>/ can add
    # machine-specific settings. Hosts override `source` with lib.mkForce.
    "niri/host.kdl".source = ./niri-host-default.kdl;
  };

  # custom.kdl belongs to the user, so it must not appear in xdg.configFile:
  # that would install a read-only store symlink and defeat the purpose of a
  # file meant to be edited. When absent, copy the previous location if present,
  # otherwise seed the template. Existing files and the old copy are retained.
  #
  # The copy is a one-shot: the destination stays a plain writable file, and
  # nothing here reads it back, so a hand edit never makes the system profile
  # dirty or gets reported as a conflict. install is used instead of cp
  # because cp carries the source mode over, and a file in the nix store is
  # read-only: the seeded overlay would come out 0444, and neither a text
  # editor nor NiriMod could save into it.
  home.activation.seedNiriCustomConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    custom_config=${lib.escapeShellArg "${config.xdg.configHome}/niri/custom.kdl"}
    old_custom_config=${lib.escapeShellArg "${config.xdg.configHome}/niri-noctalia/custom.kdl"}

    if [ ! -e "$custom_config" ]; then
      if [ -f "$old_custom_config" ]; then
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/install -D -m 0644 "$old_custom_config" "$custom_config"
      else
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/install -D -m 0644 ${./niri-custom-default.kdl} "$custom_config"
      fi
    else
      # Seeds written before install was used carry the read-only mode of the
      # store file, which makes the one writable file of this layer impossible
      # to edit. Correct the mode without touching the contents.
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod u+w "$custom_config"
    fi
  '';
}
