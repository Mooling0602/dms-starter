{ umbrielConfigFile, umbrielOutputFile, ... }:

# Home Manager module for the Noctalia Umbriel compositor.
#
# Umbriel configuration for this desktop. The compositor and the NixOS module
# come from nixpkgs, which installs the package into systemPackages; this
# module only installs the user configuration file.
#
# The installed file is the build-checked copy from system.nix, not the source
# path: system.nix has already run `umbriel config validate` against the same
# bytes with the same binary, and the source stays reviewable as plain TOML.

{
  xdg.configFile = {
    "umbriel/config.toml".source = umbrielConfigFile;
    "umbriel/outputs.toml".source = umbrielOutputFile;

    # Included after outputs.toml, so hosts/<host>/desktop/<name>/ can add
    # machine-specific settings. Hosts override `source` with lib.mkForce.
    "umbriel/host.toml".source = ./umbriel-host-default.toml;
  };
}
