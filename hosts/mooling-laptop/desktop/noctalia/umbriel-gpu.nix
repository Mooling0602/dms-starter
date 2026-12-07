# Ask Umbriel to render on the NVIDIA GPU and copy each frame to the Intel
# framebuffer that drives eDP-1. The wlroots patch in the desktop layer adds
# the CPU copy fallback and only activates with WLR_DRM_MGPU_CPU_COPY. Remove
# this import to return to Intel rendering; getty@tty2 stays available if the
# session fails to start.

{ config, lib, ... }:

{
  systemd.user.services.umbriel.environment = lib.mkIf (config.my.noctalia.compositor == "umbriel") {
    WLR_RENDER_DRM_DEVICE = "/dev/dri/by-path/pci-0000:01:00.0-render";
    WLR_DRM_MGPU_CPU_COPY = "1";
  };
}
