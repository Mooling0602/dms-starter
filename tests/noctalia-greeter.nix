# nix build --no-link --impure --expr 'import ./tests/noctalia-greeter.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  system = flake.nixosConfigurations.vmware;
  script = system.config.systemd.services.greetd-sync-mode.serviceConfig.ExecStart;
in
system.pkgs.runCommand "test-noctalia-greeter-without-location" {
  nativeBuildInputs = [ system.pkgs.jq ];
} ''
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME/.local/share/wallpapers"
  touch "$HOME/.local/share/wallpapers/wallpaper-dark.png"
  ${script}
  jq -e '.isLightMode == false and (.wallpaperPath | endswith("/wallpaper-dark.png"))' \
    "$HOME/.local/state/DankMaterialShell/session.json"
  touch "$out"
''
