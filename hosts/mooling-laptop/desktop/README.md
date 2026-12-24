# Host-specific desktop configuration

This directory holds desktop overrides for `mooling-laptop`. Select the active desktop with the static `desktop` binding in `hosts/mooling-laptop/default.nix`, then keep device-specific desktop settings under the matching subdirectory.

For DMS Niri and Noctalia Niri or Umbriel, the normal boot entry selects NVIDIA for compositor rendering. The `intel-compositor` specialisation selects Intel instead. NVIDIA PRIME offload remains available to games in both modes. systemd-boot lists both entries separately and does not provide a collapsible submenu. Test the new generation before relying on either choice and keep a previous generation as a fallback.

[简体中文](README.zh.md)
