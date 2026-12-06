# Host specific configuration for the umbriel-with-noctalia desktop on
# mooling-laptop.
#
# The desktop is not selected by default: hosts/mooling-laptop/default.nix still
# points at noctalia-with-niri. Switch the `desktop` let binding to
# "umbriel-with-noctalia" to try this layer, and switch it back to return.
#
# The keyboard backlight unit is reused from the sibling host directory instead
# of being copied: it only watches Noctalia's color scheme and writes sysfs, so
# it does not depend on the compositor.

{
  imports = [
    ../../../../modules/desktop/umbriel-with-noctalia/system.nix
    ../noctalia-with-niri/keyboard-backlight-sync.nix
  ];

  home-manager.sharedModules = [ ./umbriel-host.nix ];
}
