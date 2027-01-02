# nix build --offline --no-link --impure --file tests/dms-niri.nix
let
  flake = builtins.getFlake (toString ../.);
  laptop = flake.nixosConfigurations.mooling-laptop;
  inherit (laptop) pkgs;
  intel = laptop.config.specialisation.dms-intel.configuration;
  nvidia = laptop.config.specialisation.dms-nvidia.configuration;
  check = c:
    let
      hm = c.home-manager.users.${c.my.username};
      files = hm.xdg.configFile;
      fragments = hm.programs.dank-material-shell.niri.includes.filesToInclude;
    in ''
      (
        mkdir ${c.my.laptopCompositorGpu}
        cd ${c.my.laptopCompositorGpu}
        ln -s ${files.niri-config.source} hm.kdl
        ln -s ${files.niri-config-dms.source} config.kdl
        validate() { ${c.programs.niri.package}/bin/niri validate -c "$PWD/config.kdl"; }

        # The base works before DMS starts. Later, relative includes must
        # resolve beside the symlink, not beside the file in the store.
        validate
        mkdir dms
        touch ${pkgs.lib.escapeShellArgs (map (name: "dms/${name}.kdl") fragments)}
        echo 'binds { Mod+Space { spawn "custom-launcher"; }; }' > dms/binds.kdl
        echo 'layout { gaps 4; }' > dms/layout.kdl
        echo 'input { touchpad { tap; }; }' > dms/input.kdl
        validate 2>&1 | tee validate.log
        if grep -q 'optional include not found' validate.log; then exit 1; fi
        echo 'invalid-node' > dms/binds.kdl
        if validate > invalid.log 2>&1; then exit 1; fi
        grep -q 'invalid-node' invalid.log
      )
    '';
in
pkgs.runCommand "dms-niri" { } ''
  set -eo pipefail
  ${check intel}
  ${check nvidia}
  # The render node is the only difference between the two bases.
  for gpu in intel nvidia; do
    sed '/render-drm-device/d' "$gpu/hm.kdl" > "$gpu/base"
  done
  cmp intel/base nvidia/base
  cmp intel/config.kdl nvidia/config.kdl
  touch "$out"
''
