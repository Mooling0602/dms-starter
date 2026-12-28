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
  niriNvidia = niri.specialisation.nvidia-compositor.configuration;
  umbriel = (variant "umbriel").config;
  umbrielNvidia = umbriel.specialisation.nvidia-compositor.configuration;
  # Exercise the DMS host service in isolation. The host's desktop binding is
  # static, so this does not replace a full evaluation with DMS selected.
  dmsHost = ((variant "niri").extendModules {
    modules = [ ../hosts/mooling-laptop/desktop/dms/default.nix ];
  }).config;
  dmsHostNvidia = dmsHost.specialisation.nvidia-compositor.configuration;
  niriHost = c: c.home-manager.users.${c.my.username}.xdg.configFile."niri/host.kdl".source;
in
{
  niri =
    assert niri.programs.umbriel.package.drvPath == laptop.pkgs.umbriel.drvPath;
    assert niri.my.laptopCompositorGpu == "intel";
    assert niriNvidia.my.laptopCompositorGpu == "nvidia";
    assert toString (niriHost niri) != toString (niriHost niriNvidia);
    assert niri.hardware.nvidia.prime.offload.enable;
    assert niriNvidia.hardware.nvidia.prime.offload.enable;
    true;
  dms-host =
    assert builtins.head dmsHost.systemd.user.services.niri.serviceConfig.ExecStart == "";
    assert dmsHost.systemd.user.services.niri.serviceConfig.ExecStart != dmsHostNvidia.systemd.user.services.niri.serviceConfig.ExecStart;
    assert dmsHostNvidia.hardware.nvidia.prime.offload.enable;
    true;
  umbriel =
    assert umbriel.programs.umbriel.package.drvPath != laptop.pkgs.umbriel.drvPath;
    assert umbriel.programs.umbriel.portalPackage.drvPath == laptop.pkgs.xdg-desktop-portal-umbriel.drvPath;
    assert !(builtins.elem "https://noctalia.cachix.org" umbriel.nix.settings.extra-substituters);
    assert umbrielNvidia.programs.umbriel.package.drvPath == umbriel.programs.umbriel.package.drvPath;
    assert builtins.elem umbriel.programs.umbriel.package umbriel.home-manager.extraSpecialArgs.umbrielConfigFile.nativeBuildInputs;
    assert umbriel.systemd.user.services.umbriel.environment.WLR_RENDER_DRM_DEVICE == "/dev/dri/by-path/pci-0000:00:02.0-render";
    assert !(builtins.hasAttr "WLR_DRM_MGPU_CPU_COPY" umbriel.systemd.user.services.umbriel.environment);
    assert umbrielNvidia.systemd.user.services.umbriel.environment.WLR_RENDER_DRM_DEVICE == "/dev/dri/by-path/pci-0000:01:00.0-render";
    assert umbrielNvidia.systemd.user.services.umbriel.environment.WLR_DRM_MGPU_CPU_COPY == "1";
    assert umbrielNvidia.hardware.nvidia.prime.offload.enable;
    true;
}
