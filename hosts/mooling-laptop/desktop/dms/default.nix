{ config, lib, pkgs, ... }:

let
  renderDevice = if config.my.laptopCompositorGpu == "intel"
    then "/dev/dri/by-path/pci-0000:00:02.0-render"
    else "/dev/dri/by-path/pci-0000:01:00.0-render";
  gpuConfig = pkgs.writeText "laptop-dms-niri-gpu.kdl" ''
    debug {
      render-drm-device ${builtins.toJSON renderDevice}
    }
  '';
  niri = config.programs.niri.package;
  startNiri = pkgs.writeShellScript "laptop-dms-niri-session" ''
    set -eu
    umask 077
    config_file="''${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl"
    if [ ! -f "$config_file" ]; then
      if [ -f /etc/niri/config.kdl ]; then
        config_file=/etc/niri/config.kdl
      else
        config_file=${lib.escapeShellArg "${lib.getOutput "doc" niri}/share/doc/niri/default-config.kdl"}
      fi
    fi
    wrapper="$XDG_RUNTIME_DIR/laptop-dms-niri-config.kdl"
    printf 'include %s\ninclude %s\n' \
      "$(${pkgs.jq}/bin/jq -n -r --arg value "$config_file" '$value | @json')" \
      ${lib.escapeShellArg (builtins.toJSON (toString gpuConfig))} > "$wrapper"
    exec ${niri}/bin/niri --session --config "$wrapper"
  '';
in
{
  # Keep the DMS config writable and include it before the host GPU override.
  # The Niri service gets a command-line config, not an exported NIRI_CONFIG,
  # so applications do not mistake the temporary wrapper for the DMS config.
  systemd.user.services.niri.serviceConfig.ExecStart = lib.mkIf (config.my.compositor == "niri")
    (lib.mkForce [ "" (toString startNiri) ]);
}
