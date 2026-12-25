{ config, lib, ... }:

let
  cfg = config.my.laptopCompositorGpu;
  supported = builtins.elem config.my.desktopLayer [ "dms" "noctalia" ]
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
    home-manager.extraSpecialArgs.laptopCompositorRenderDevice =
      if cfg == "intel" then "/dev/dri/by-path/pci-0000:00:02.0-render"
      else "/dev/dri/by-path/pci-0000:01:00.0-render";
  };
}
