{ config, lib, ... }:

let
  inherit (lib) mkOption types;
  # These tokens are also used in GRUB identifiers and environment variables.
  variant = types.submodule {
    options = {
      gpu = mkOption {
        type = types.nullOr (types.strMatching "[A-Za-z][A-Za-z0-9_-]*");
        default = null;
        description = "Render choice, or null when this desktop has no GPU selector.";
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
  profiles = config.provide.my.bootProfiles;
  targets = lib.concatMap (p: map (v: v.specialisation) p.variants) profiles;
  children = lib.remove null targets;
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

  # Validate the same manifest regardless of the selected bootloader.
  config.assertions = lib.mkIf (profiles != [ ]) [
    {
      assertion = lib.allUnique (map (p: p.id) profiles);
      message = "Boot profile IDs must be unique.";
    }
    {
      assertion = lib.all (p: let gpus = map (v: v.gpu) p.variants; in
        lib.allUnique gpus && (builtins.length gpus == 1 || !(builtins.elem null gpus))) profiles;
      message = "Each boot profile needs unique GPU choices or a single variant without a GPU selector.";
    }
    {
      assertion = lib.count (t: t == null) targets == 1
        && lib.any (v: v.specialisation == null) (builtins.head profiles).variants;
      message = "Boot profiles must include the base system exactly once, in the first profile.";
    }
    {
      assertion = lib.sort builtins.lessThan children == builtins.attrNames config.specialisation;
      message = "Boot profiles must cover each direct specialisation exactly once and no other targets.";
    }
    {
      assertion = lib.all (p: lib.all (v:
        if v.specialisation == null then p.id == config.my.desktop
        else !(config.specialisation ? ${v.specialisation})
          || p.id == config.specialisation.${v.specialisation}.configuration.my.desktopLayer
      ) p.variants) profiles;
      message = "Each boot profile must match the desktop of its boot targets.";
    }
  ];
}
