{ config, lib, ... }:

let
  cfg = config.my.laptopCompositorGpu;
  supported = !config.my.noDisplay
    && builtins.elem config.my.desktopLayer [ "dms" "noctalia" ]
    && builtins.elem config.my.compositor [ "niri" "umbriel" ];
in
{
  options.my.laptopCompositorGpu = lib.mkOption {
    type = lib.types.enum [ "intel" "nvidia" ];
    default = "intel";
    description = "GPU used to render the laptop compositor, independent of application offload.";
  };

  config = lib.mkIf supported {
    specialisation.nvidia-compositor.configuration.my.laptopCompositorGpu = lib.mkForce "nvidia";
    # Advertise only the desktop actually imported by this host. The base
    # system renders on Intel even when NVIDIA is the preferred menu entry.
    provide.my.bootProfiles = lib.mkIf (!config.isSpecialisation) [ {
      id = config.my.desktopLayer;
      title = if config.my.desktopLayer == "dms" then "DankMaterialShell" else "Noctalia";
      variants = [
        { gpu = "NVIDIA"; specialisation = "nvidia-compositor"; }
        { gpu = "Intel"; }
      ];
    } ];

    home-manager.extraSpecialArgs.laptopCompositorRenderDevice =
      if cfg == "intel" then "/dev/dri/by-path/pci-0000:00:02.0-render"
      else "/dev/dri/by-path/pci-0000:01:00.0-render";
  };
}
