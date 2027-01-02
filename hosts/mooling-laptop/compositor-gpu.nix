{ config, lib, ... }:

let
  cfg = config.my.laptopCompositorGpu;
  supported = !config.my.noDisplay
    && builtins.elem config.my.desktopLayer [ "dms" "noctalia" ]
    && config.my.compositors != [ ]
    && builtins.all (name: builtins.elem name [ "niri" "umbriel" ]) config.my.compositors;
in
{
  options.my.laptopCompositorGpu = lib.mkOption {
    type = lib.types.enum [ "intel" "nvidia" ];
    default = "intel";
    description = "GPU used to render the laptop compositor, independent of application offload.";
  };

  config = lib.mkIf supported {
    # The bootloader cannot infer which device the compositor actually uses.
    assertions = map (v: let
      name = v.specialisation;
      target = if name == null then config else config.specialisation.${name}.configuration;
    in {
      assertion = (name != null && !(config.specialisation ? ${name}))
        || (v.gpu != null && lib.toLower v.gpu == target.my.laptopCompositorGpu);
      message = "The laptop boot profile GPU must match my.laptopCompositorGpu for ${if name == null then "the base system" else name}.";
    }) (lib.concatMap (p: p.variants) config.provide.my.bootProfiles);

    home-manager.extraSpecialArgs.laptopCompositorRenderDevice =
      if cfg == "intel" then "/dev/dri/by-path/pci-0000:00:02.0-render"
      else "/dev/dri/by-path/pci-0000:01:00.0-render";
  };
}
