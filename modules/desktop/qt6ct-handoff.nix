{ config, lib, pkgs, ... }:

let
  target = "qt6ct/qt6ct.conf";
  declared = config.qt.qt6ctSettings != null;
  linkTarget = lib.escapeShellArg config.xdg.configFile.${target}.target;
  dmsSeed = pkgs.writeText "dms-qt6ct.conf" ''
    [Appearance]
    custom_palette=true
    color_scheme_path=${config.xdg.dataHome}/color-schemes/DankMatugen.colors
  '';
  paths = ''
    qt6ct_file=${lib.escapeShellArg "${config.xdg.configHome}/${target}"}
    qt6ct_saved="$qt6ct_file.writable"
  '';
in
{
  # DMS rewrites the file itself, not just the palette. Keep the regular file
  # beside the standard path while Noctalia owns the Home Manager link.
  config = lib.mkMerge [
    (lib.mkIf declared {
      # Bypass the fixed backup suffix for this target only. Before linking,
      # move regular files out of the way and reject unexpected objects.
      xdg.configFile.${target}.force = true;
      home.activation.saveWritableQt6ct = lib.hm.dag.entryBetween
        [ "linkGeneration" ] [ "writeBoundary" ] (paths + ''
          if [[ -L "$qt6ct_file" ]]; then
            if [[ $(readlink -- "$qt6ct_file") != ${builtins.storeDir}/*-home-manager-files/${linkTarget} ]]; then
              echo "Refusing to replace an unmanaged link: $qt6ct_file" >&2
              exit 1
            fi
          elif [[ -f "$qt6ct_file" ]]; then
            if [[ -L "$qt6ct_saved" || ( -e "$qt6ct_saved" && ! -f "$qt6ct_saved" ) ]]; then
              echo "Invalid writable Qt6 configuration: $qt6ct_saved" >&2
              exit 1
            fi
            # Preserve a previous copy if another application recreated the file.
            run ${pkgs.coreutils}/bin/mv -T --backup=numbered -- "$qt6ct_file" "$qt6ct_saved" || exit 1
          elif [[ -e "$qt6ct_file" ]]; then
            echo "Refusing to replace a special file: $qt6ct_file" >&2
            exit 1
          fi
        '');
    })

    (lib.mkIf (!declared) {
      # Matugen refreshes the timestamp but does not create the file. After
      # link cleanup, prefer a saved copy and seed only when both paths are free.
      home.activation.restoreWritableQt6ct = lib.hm.dag.entryAfter [ "linkGeneration" ] (paths + ''
        if [[ ! -e "$qt6ct_file" && ! -L "$qt6ct_file" ]]; then
          if [[ -f "$qt6ct_saved" && ! -L "$qt6ct_saved" ]]; then
            run ${pkgs.coreutils}/bin/mv -T --no-clobber -- "$qt6ct_saved" "$qt6ct_file" || exit 1
          elif [[ ! -e "$qt6ct_saved" && ! -L "$qt6ct_saved" ]]; then
            run ${pkgs.coreutils}/bin/mkdir -p -- "''${qt6ct_file%/*}"
            run ${pkgs.coreutils}/bin/cp -T --update=none --no-preserve=mode -- ${dmsSeed} "$qt6ct_file"
          fi
        fi
      '');
    })
  ];
}
