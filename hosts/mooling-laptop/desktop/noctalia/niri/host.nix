{ laptopCompositorRenderDevice, lib, pkgs, ... }:

# Home-manager module, reached through home-manager.sharedModules in
# ../default.nix: host desktop directories are imported as system modules, so
# they cannot set Home Manager options directly.
#
# Replaces the desktop layer's empty niri/host.kdl, which is included after the
# generated output policy in the shared niri config.

{
  xdg.configFile."niri/host.kdl".source = lib.mkForce (pkgs.writeText "laptop-niri-host.kdl"
    (builtins.replaceStrings [ "@RENDER_DEVICE@" ] [ laptopCompositorRenderDevice ]
      (builtins.readFile ./host.kdl)));
}
