# Evaluate without switching a system:
# nix eval --offline --impure --json --expr 'import ./tests/laptop-compositor-gpu-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;
  laptop = flake.nixosConfigurations.mooling-laptop;
  variant = compositor: laptop.extendModules {
    modules = [ { my.compositor = lib.mkForce compositor; } ];
  };
  niri = (variant "niri").config;
  niriIntel = niri.specialisation.intel-compositor.configuration;
  umbriel = (variant "umbriel").config;
  umbrielIntel = umbriel.specialisation.intel-compositor.configuration;
  # Exercise the DMS host service in isolation. The host's desktop binding is
  # static, so this does not replace a full evaluation with DMS selected.
  dmsHost = ((variant "niri").extendModules {
    modules = [ ../hosts/mooling-laptop/desktop/dms/default.nix ];
  }).config;
  dmsHostIntel = dmsHost.specialisation.intel-compositor.configuration;
  niriHost = c: c.home-manager.users.${c.my.username}.xdg.configFile."niri/host.kdl".source;
in
{
  niri =
    assert niri.my.laptopCompositorGpu == "nvidia";
    assert niriIntel.my.laptopCompositorGpu == "intel";
    assert toString (niriHost niri) != toString (niriHost niriIntel);
    assert niri.hardware.nvidia.prime.offload.enable;
    assert niriIntel.hardware.nvidia.prime.offload.enable;
    true;
  dms-host =
    assert builtins.head dmsHost.systemd.user.services.niri.serviceConfig.ExecStart == "";
    assert dmsHost.systemd.user.services.niri.serviceConfig.ExecStart != dmsHostIntel.systemd.user.services.niri.serviceConfig.ExecStart;
    assert dmsHostIntel.hardware.nvidia.prime.offload.enable;
    true;
  umbriel =
    assert umbriel.systemd.user.services.umbriel.environment.WLR_RENDER_DRM_DEVICE == "/dev/dri/by-path/pci-0000:01:00.0-render";
    assert umbriel.systemd.user.services.umbriel.environment.WLR_DRM_MGPU_CPU_COPY == "1";
    assert umbrielIntel.systemd.user.services.umbriel.environment.WLR_RENDER_DRM_DEVICE == "/dev/dri/by-path/pci-0000:00:02.0-render";
    assert !(builtins.hasAttr "WLR_DRM_MGPU_CPU_COPY" umbrielIntel.systemd.user.services.umbriel.environment);
    assert umbrielIntel.hardware.nvidia.prime.offload.enable;
    true;
}
