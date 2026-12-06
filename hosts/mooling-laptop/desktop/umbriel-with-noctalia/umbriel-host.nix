{ lib, ... }:

# Home-manager module, reached through home-manager.sharedModules in
# ./default.nix: host desktop directories are imported as system modules, so
# they cannot set Home Manager options directly.
#
# Replaces the desktop layer's default umbriel/host.toml, which
# umbriel-config.toml includes at its end.

{
  xdg.configFile."umbriel/host.toml".source = lib.mkForce ./umbriel-host.toml;
}
