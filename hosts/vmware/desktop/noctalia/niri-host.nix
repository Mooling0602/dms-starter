{ lib, ... }:

# Home-manager module, reached through home-manager.sharedModules in
# ./default.nix: host desktop directories are imported as system modules, so
# they cannot set Home Manager options directly.
#
# Replaces the desktop layer's empty niri/host.kdl, which is included
# at the end of the shared niri config.

{
  xdg.configFile."niri/host.kdl".source = lib.mkForce ./niri-host.kdl;
}
