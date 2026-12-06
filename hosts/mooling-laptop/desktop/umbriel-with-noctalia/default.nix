# Host specific configuration for the umbriel-with-noctalia desktop on
# mooling-laptop.
#
# hosts/mooling-laptop/default.nix selects this layer through its `desktop` let
# binding; switch that binding back to "noctalia-with-niri" to return.
#
# The keyboard backlight unit is reused from the sibling host directory instead
# of being copied: it only watches Noctalia's color scheme and writes sysfs, so
# it does not depend on the compositor.

{
  imports = [
    ../../../../modules/desktop/umbriel-with-noctalia/system.nix
    ../noctalia-with-niri/keyboard-backlight-sync.nix
    ./umbriel-gpu.nix
  ];

  home-manager.sharedModules = [ ./umbriel-host.nix ];
}
