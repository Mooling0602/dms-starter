{ config, lib, ... }:

{
  options = {
    # Device identity is assigned by each host's hosts/<host>/default.nix; no
    # default is set here, so a missing assignment fails evaluation with
    # "accessed but has no value defined" instead of silently becoming a user
    # named "user".
    my.username = lib.mkOption {
      type = lib.types.str;
      description = "Primary username of this host. Set in hosts/<host>/default.nix.";
    };

    my.hostname = lib.mkOption {
      type = lib.types.str;
      description = "Hostname of this host, used for machine-specific guards.";
    };

    # Desktop module this host declares, corresponding to
    # hosts/<host>/desktop/<name>/. Used only by other modules for conditions
    # such as mkIf config.my.desktop == "kde-plasma". The module itself is
    # still selected by imports in hosts/<host>/default.nix: imports are
    # evaluated before config, so a same-named let binding drives them there.
    # Consistency with the imported implementation is asserted by each
    # implementation module.
    my.desktop = lib.mkOption {
      type = lib.types.str;
      description = "Active desktop module name for this host, set in hosts/<host>/default.nix.";
    };

    # Output scale of this host's main display. Read by anything that has to
    # compensate for the compositor scale on its own; keep it equal to the
    # `scale` of the matching niri output block. 1.0 means no scaling.
    my.displayScale = lib.mkOption {
      type = lib.types.float;
      default = 1.0;
      description = "Compositor output scale of this host's main display, set in hosts/<host>/default.nix.";
    };

    my.passwordlessSudo = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether the primary user may run sudo without a password.";
    };

    # Optional coordinates for anything that has to tell day from night.
    # Shared by both sides of the schedule when present: the desktop layer
    # hands it to Noctalia's [location] table, and the login screen uses it to
    # pick its light or dark appearance before any user session exists. They must
    # agree, or the greeter and the desktop would flip at different times.
    #
    # Coordinates rather than an address because the login screen has to decide
    # before the network is usable: a geocoded address would need a round trip
    # and would leave the first boot of the day in a default mode.
    my.solarLocation = {
      latitude = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "Optional latitude in decimal degrees, used with longitude for sunrise and sunset.";
      };
      longitude = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "Optional longitude in decimal degrees, used with latitude for sunrise and sunset.";
      };
    };

    # Set to true by whichever desktop implementation is loaded.
    my.desktopImplementationLoaded = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether any modules/desktop/<name>/system.nix implementation was imported.";
    };
  };

  config.assertions = [
    {
      assertion = (config.my.solarLocation.latitude == null) == (config.my.solarLocation.longitude == null);
      message = "my.solarLocation.latitude and longitude must both be set or both omitted.";
    }
    {
      assertion = config.my.desktopImplementationLoaded;
      message = ''
        没有任何桌面实现被加载：my.desktop 声明的是 "${config.my.desktop}"，
        但没有任何 modules/desktop/<name>/system.nix 被导入。

        通常意味着 hosts/<host>/desktop/${config.my.desktop}/default.nix 的
        imports 里漏掉了
          ../../../../modules/desktop/${config.my.desktop}/system.nix
        或者路径写错后被执行期求值的 optionalImports 静默跳过（会伴随一条
        求值警告）。桌面实现的名字由它自己的目录名推导，无需手工维护。
      '';
    }
  ];
}
