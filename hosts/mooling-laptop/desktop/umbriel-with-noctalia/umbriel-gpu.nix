{ ... }:

# Render Umbriel on the NVIDIA dGPU while Intel keeps driving eDP-1. The panel
# is wired to the Intel card, so the compositor still scans out through i915;
# WLR_RENDER_DRM_DEVICE only moves composition to the RTX 3050. gpu-screen-recorder
# captures and encodes through the Intel KMS device, so this keeps composition
# off the GPU that handles capture and VAAPI encoding during recording.
#
# The by-path link follows the PCI address, so it survives DRM card renumbering.
# Remove this unit override to fall back to Intel rendering.
{
  systemd.user.services.umbriel.environment.WLR_RENDER_DRM_DEVICE =
    "/dev/dri/by-path/pci-0000:01:00.0-render";
}
