{ lib, ... }:

# Home-manager module, reached through home-manager.sharedModules in
# ../default.nix: host desktop directories are imported as system modules, so
# they cannot set Home Manager options directly.
#
# Replaces the desktop layer's default umbriel/host.toml, which
# umbriel-config.toml includes after the generated output policy.

{
  xdg.configFile."umbriel/host.toml".source = lib.mkForce ./host.toml;
}
