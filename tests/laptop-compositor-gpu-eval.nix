# Evaluate without switching a system:
# nix eval --offline --impure --json --expr 'import ./tests/laptop-compositor-gpu-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;
  laptop = flake.nixosConfigurations.mooling-laptop;
  variant = compositor: laptop.extendModules {
    modules = [ {
      my.defaultCompositor = compositor;
      my.compositors = [ compositor ];
    } ];
  };
  niri = (variant "niri").config;
  niriNvidia = niri.specialisation.noctalia-nvidia.configuration;
  umbriel = (variant "umbriel").config;
  umbrielNvidia = umbriel.specialisation.noctalia-nvidia.configuration;
  dmsHost = laptop.config.specialisation.dms-intel.configuration;
  dmsHostNvidia = laptop.config.specialisation.dms-nvidia.configuration;
  checkDms = c: gpu: device:
    let
      hm = c.home-manager.users.${c.my.username};
      service = c.systemd.user.services.niri or { };
    in
    assert c.my.desktopLayer == "dms" && c.my.compositor == "niri";
    assert c.my.laptopCompositorGpu == gpu && c.hardware.nvidia.prime.offload.enable;
    assert !(service ? serviceConfig.ExecStart);
    assert !(service ? environment.NIRI_CONFIG);
    assert hm.programs.dank-material-shell.settings.updaterUpgradeInWindow;
    assert hm.xdg.configFile.niri-config.target == ".config/niri/hm.kdl";
    assert lib.hasInfix ''render-drm-device "${device}"'' hm.programs.niri.finalConfig;
    true;
  niriHost = c: c.home-manager.users.${c.my.username}.xdg.configFile."niri/host.kdl".source;
  checkBoth = c: gpu: device:
    let
      services = c.systemd.user.services;
      hm = c.home-manager.users.${c.my.username};
    in
    assert c.my.compositors == [ "umbriel" "niri" ];
    assert c.my.laptopCompositorGpu == gpu;
    assert c.services.displayManager.defaultSession == "umbriel";
    assert c.programs.niri.package.drvPath == niri.programs.niri.package.drvPath;
    assert c.programs.umbriel.package.drvPath == umbriel.programs.umbriel.package.drvPath;
    assert services.umbriel.environment.WLR_RENDER_DRM_DEVICE == device;
    assert (services.umbriel.environment ? WLR_DRM_MGPU_CPU_COPY) == (gpu == "nvidia");
    assert !(services.niri.environment ? WLR_RENDER_DRM_DEVICE);
    assert !(services.niri.environment ? WLR_DRM_MGPU_CPU_COPY);
    assert !(services.niri.environment ? NIRI_CONFIG);
    assert !(hm.systemd.user.sessionVariables ? WLR_RENDER_DRM_DEVICE);
    assert !(hm.systemd.user.sessionVariables ? XDG_CURRENT_DESKTOP);
    assert niriHost c == niriHost (if gpu == "intel" then niri else niriNvidia);
    assert hm.xdg.configFile ? "umbriel/host.toml";
    assert !(hm.xdg.configFile ? "niri/hm.kdl");
    assert c.hardware.nvidia.prime.offload.enable;
    true;
in
{
  both =
    assert checkBoth laptop.config "intel" "/dev/dri/by-path/pci-0000:00:02.0-render";
    assert checkBoth laptop.config.specialisation.noctalia-nvidia.configuration "nvidia" "/dev/dri/by-path/pci-0000:01:00.0-render";
    true;
  niri =
    assert niri.programs.umbriel.package.drvPath == laptop.pkgs.umbriel.drvPath;
    assert niri.my.laptopCompositorGpu == "intel";
    assert niriNvidia.my.laptopCompositorGpu == "nvidia";
    assert toString (niriHost niri) != toString (niriHost niriNvidia);
    assert niri.hardware.nvidia.prime.offload.enable;
    assert niriNvidia.hardware.nvidia.prime.offload.enable;
    true;
  dms-host =
    assert checkDms dmsHost "intel" "/dev/dri/by-path/pci-0000:00:02.0-render";
    assert checkDms dmsHostNvidia "nvidia" "/dev/dri/by-path/pci-0000:01:00.0-render";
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
