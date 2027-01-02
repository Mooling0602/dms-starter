# The laptop compositor GPU option selects the render device. NVIDIA rendering requires
# copies to the Intel framebuffer; the wlroots patch adds the CPU fallback.
# getty@tty2 stays available if the session fails to start.

{ config, lib, pkgs, ... }:

{
  config = lib.mkIf (builtins.elem "umbriel" config.my.compositors) {
    programs.umbriel.package = pkgs.umbriel.override {
      wlroots_0_20 = pkgs.wlroots_0_20.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          ../../../../../patches/wlroots-0.20-mgpu-cpu-copy.patch
        ];
      });
    };

    systemd.user.services.umbriel.environment = {
      WLR_RENDER_DRM_DEVICE = if config.my.laptopCompositorGpu == "intel"
        then "/dev/dri/by-path/pci-0000:00:02.0-render"
        else "/dev/dri/by-path/pci-0000:01:00.0-render";
    } // lib.optionalAttrs (config.my.laptopCompositorGpu == "nvidia") {
      WLR_DRM_MGPU_CPU_COPY = "1";
    };
  };
}
