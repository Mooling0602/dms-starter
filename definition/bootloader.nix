{ lib, ... }:

let
  inherit (lib) mkOption types;
  # These tokens are also used in GRUB identifiers and environment variables.
  variant = types.submodule {
    options = {
      gpu = mkOption {
        type = types.strMatching "[A-Za-z][A-Za-z0-9_-]*";
        description = "Render choice within this desktop.";
      };
      specialisation = mkOption {
        type = types.nullOr (types.strMatching "[a-zA-Z0-9_][a-zA-Z0-9_.-]*");
        default = null;
        description = "Name of a direct specialisation, or null for the base system.";
      };
    };
  };
  profile = types.submodule ({ config, ... }: {
    options = {
      id = mkOption { type = types.strMatching "[a-z][a-z0-9-]*"; };
      title = mkOption {
        type = types.strMatching "[A-Za-z0-9][A-Za-z0-9 ._+-]*";
        default = config.id;
      };
      variants = mkOption {
        type = types.nonEmptyListOf variant;
        description = "Ordered render choices, preferred choice first.";
      };
    };
  });
in
{
  options.my.bootloader = mkOption {
    type = types.enum [ "systemd-boot" "grub" ];
    description = "Bootloader implementation selected by the host.";
  };

  options.provide.my.bootProfiles = mkOption {
    type = types.listOf profile;
    internal = true;
    default = [ ];
    description = "Bootable desktop profiles, preferred desktop first. An empty list keeps the native menu.";
  };
}
