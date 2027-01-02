# nix build --offline --no-link --impure --file tests/noctalia-sessions.nix
# Validate real laptop files without building NiriMod or compiling the laptop's
# experimental Niri. The same Nixpkgs Niri used by niri.nix checks the KDL and
# supplies a native session entry for the greeter discovery test.
let
  flake = builtins.getFlake (toString ../.);
  laptop = flake.nixosConfigurations.mooling-laptop;
  inherit (laptop) pkgs;
  intel = laptop.config;
  nvidia = intel.specialisation.noctalia-nvidia.configuration;
  umbriel = intel.programs.umbriel.package;
  greeter = intel.services.displayManager.noctalia-greeter.package;
  check = c:
    let
      hm = c.home-manager.users.${c.my.username};
      file = name: hm.xdg.configFile.${name}.source;
      device = c.systemd.user.services.umbriel.environment.WLR_RENDER_DRM_DEVICE;
    in ''
      (
        mkdir ${c.my.laptopCompositorGpu}
        cd ${c.my.laptopCompositorGpu}
        mkdir niri umbriel
        ln -s ${file "niri/config.kdl"} niri/config.kdl
        ln -s ${file "niri/host.kdl"} niri/host.kdl
        ln -s ${file "niri/outputs.kdl"} niri/outputs.kdl
        ln -s ${file "umbriel/config.toml"} umbriel/config.toml
        ln -s ${file "umbriel/host.toml"} umbriel/host.toml
        ln -s ${file "umbriel/outputs.toml"} umbriel/outputs.toml
        grep -F 'render-drm-device "${device}"' niri/host.kdl
        if grep -F 'dms/' niri/config.kdl; then exit 1; fi
        niri validate -c "$PWD/niri/config.kdl"
        umbriel config validate -c "$PWD/umbriel/config.toml"

        cp ${../modules/desktop/noctalia/compositor/niri/niri-custom-default.kdl} niri/custom.kdl
        for pair in niri:kdl umbriel:toml; do
          name=''${pair%:*}
          ext=''${pair#*:}
          noctalia theme ${../assets/wallpaper-dark-cyrene.png} --dark \
            --scheme ${hm.programs.noctalia.settings.theme.wallpaper_scheme} \
            -r "$PWD/../$name-palette.$ext:$PWD/$name/noctalia.$ext"
          test -s "$name/noctalia.$ext"
        done
        niri validate -c "$PWD/niri/config.kdl" 2>&1 | tee validate.log
        if grep -q 'optional include not found' validate.log; then exit 1; fi
        umbriel config validate -c "$PWD/umbriel/config.toml"

        grep -Fx 'org.freedesktop.impl.portal.InputCapture=niri-input' ${file "xdg-desktop-portal/niri-portals.conf"}
        grep -Fx 'org.freedesktop.impl.portal.InputCapture=umbriel' ${file "xdg-desktop-portal/umbriel-portals.conf"}
        if grep -E 'niri-input|umbriel|gnome' ${file "xdg-desktop-portal/portals.conf"}; then exit 1; fi
        grep -Fx 'ConditionEnvironment=XDG_CURRENT_DESKTOP=niri' ${file "systemd/user/niri-input-portal.service"}
        grep -Fx 'PartOf=graphical-session.target' ${file "systemd/user/noctalia.service"}
      )
    '';
  files = intel.home-manager.users.${intel.my.username}.xdg.configFile;
in
pkgs.runCommand "noctalia-sessions" {
  nativeBuildInputs = [ pkgs.niri umbriel pkgs.noctalia greeter ];
} ''
  set -eo pipefail
  export HOME="$PWD/home"
  mkdir "$HOME"
  XDG_DATA_DIRS=${pkgs.niri}/share:${umbriel}/share noctalia-greeter sessions | sort > sessions
  printf 'Niri\nUmbriel\n' | diff -u - sessions
  ln -s ${files."noctalia/niri-palette.kdl".source} niri-palette.kdl
  ln -s ${files."noctalia/umbriel-palette.toml".source} umbriel-palette.toml
  ${check intel}
  ${check nvidia}
  cmp intel/niri/config.kdl nvidia/niri/config.kdl
  cmp intel/umbriel/config.toml nvidia/umbriel/config.toml
  touch "$out"
''
