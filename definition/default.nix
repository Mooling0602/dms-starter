{ config, hostname, lib, ... }:

let
  cfg = config.my;
  provided = config.provide.my;
  users = if cfg.userlist == [ ] then [ cfg.username ] else cfg.userlist;

  # Keep login names within the portable Linux subset so shadow tools and
  # POSIX APIs can use them without quoting. Nix attribute names accept any
  # string, so an invalid name would otherwise surface only later in an
  # unrelated module or during activation.
  isValidUsername = name:
    builtins.stringLength name <= 32
    && builtins.match "[a-z_][a-z0-9_-]*" name != null;

  # hosts/<hostname>/ is both a directory name and networking.hostName, so it
  # must be one lowercase RFC 1123 label rather than a dotted domain name.
  isValidHostname = name:
    builtins.stringLength name <= 63
    && name != "localhost"
    && builtins.match "[a-z0-9]([a-z0-9-]*[a-z0-9])?" name != null;
in
{
  imports = [
    ./bootloader.nix
    (lib.mkAliasOptionModule [ "my" "compositor" ] [ "my" "defaultCompositor" ])
  ];

  options.my = {
    hostname = lib.mkOption {
      type = lib.types.str;
      description = "Host directory name.";
    };
    username = lib.mkOption {
      type = lib.types.str;
      description = "Primary owner username.";
    };
    userlist = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Users managed by this configuration; an empty list selects the owner.";
    };
    admins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ cfg.username ];
      description = "Users with wheel and administrator access; defaults to the owner and must include the owner.";
    };
    inputAccessUsers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ cfg.username ];
      description = "Users granted input and uinput access on graphical hosts; defaults to the owner and must include the owner.";
    };
    locale = lib.mkOption {
      type = lib.types.str;
      default = "en_US.UTF-8";
      description = "Default system locale.";
    };
    timeZone = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Explicit time zone, or null to derive it from the locale.";
    };

    passwordlessSudo = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether the primary user may run sudo without a password.";
    };

    fileManager.useCustom = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether another module selects the default file manager.";
    };

    wine.enableFishOverrides = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to install the Fish override for Wine environment variables.";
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
    solarLocation = {
      latitude = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "Optional latitude in decimal degrees.";
      };
      longitude = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "Optional longitude in decimal degrees.";
      };
    };
    noDisplay = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether this host runs without a graphical desktop.";
    };
    displayScale = lib.mkOption {
      type = lib.types.float;
      default = 1.0;
      description = "Default display scale.";
    };
    displayProtocol = lib.mkOption {
      type = lib.types.enum [ "auto" "wayland" "x11" ];
      default = "auto";
      description = "Required display protocol, or auto to allow different protocols.";
    };
    desktop = lib.mkOption {
      type = lib.types.nullOr lib.types.nonEmptyStr;
      default = null;
      description = "Base desktop of the host, also used when multiple desktops are disabled.";
    };
    multipleDesktops = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Build all enabled desktops. Set false explicitly to build only my.desktop.";
    };
    enabledDesktopLists = lib.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = [ ];
      description = "Desktop module names to build in multi-desktop mode, including my.desktop.";
    };
    desktopLayer = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Desktop implementation active in this boot target.";
    };
    defaultCompositor = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Default login session within the selected desktop.";
    };
    compositors = lib.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = lib.optional (cfg.defaultCompositor != null) cfg.defaultCompositor;
      defaultText = lib.literalExpression "[ config.my.defaultCompositor ]";
      description = "Compositor sessions configured together for the selected desktop.";
    };
    loginManager = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Selected login manager, or null for the desktop default.";
    };
  };

  options.provide.my = {
    compositorCandidates = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      internal = true;
      description = "Compositors provided by the selected desktop layer.";
    };
    loginManagerCandidates = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      internal = true;
      description = "Login managers provided by the selected desktop layer.";
    };
    compositorDisplayProtocol = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      internal = true;
      description = "Display protocol declared by the selected compositor.";
    };
    loginManagerDisplayProtocol = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      internal = true;
      description = "Display protocol declared by the selected login manager.";
    };
    desktopImplementationLoaded = lib.mkOption {
      type = lib.types.bool;
      default = false;
      internal = true;
      description = "Whether a desktop implementation was imported.";
    };
    x11Monitor = lib.mkOption {
      type = lib.types.nullOr lib.types.nonEmptyStr;
      default = null;
      internal = true;
      description = "Logical monitor whose effective scale sets the session-wide X11 Xft DPI; null uses my.displayScale.";
    };
    displayBindings = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          output = lib.mkOption {
            type = lib.types.nonEmptyStr;
            description = "Physical or virtual output selector used by the compositor.";
          };
          mode = lib.mkOption {
            type = lib.types.nonEmptyStr;
            description = "Exact output mode, including refresh rate.";
          };
          vrr = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether to enable variable refresh rate on this output.";
          };
          scale = lib.mkOption {
            type = lib.types.nullOr lib.types.float;
            default = null;
            description = "Optional monitor scale; null uses my.displayScale.";
          };
          transform = lib.mkOption {
            type = lib.types.enum [
              0
              90
              180
              270
            ];
            default = 0;
            description = "Output rotation in counter-clockwise degrees: 0, 90, 180, or 270.";
          };
        };
      });
      default = { };
      internal = true;
      description = "Display policy and physical output bindings keyed by logical monitor name.";
    };
  };

  config.assertions = [
    {
      assertion = cfg.hostname == hostname;
      message = "my.hostname must match the host directory name.";
    }
    {
      assertion = isValidHostname cfg.hostname;
      message = "my.hostname must be a lowercase DNS label of at most 63 characters, using only letters, digits, and hyphens, not starting or ending with a hyphen, and not localhost.";
    }
    {
      assertion = !(builtins.elem "root" users) && builtins.elem cfg.username users;
      message = "my.userlist must include my.username and must not include root.";
    }
    {
      assertion = isValidUsername cfg.username;
      message = "my.username must be 1 to 32 characters using lowercase letters, digits, underscores, or hyphens, and must not start with a digit or hyphen.";
    }
    {
      assertion = builtins.all isValidUsername users;
      message = "Every entry in my.userlist must be 1 to 32 characters using lowercase letters, digits, underscores, or hyphens, and must not start with a digit or hyphen.";
    }
    {
      assertion = builtins.elem cfg.username cfg.admins && builtins.all (name: builtins.elem name users) cfg.admins;
      message = "my.admins must include my.username, and every entry must belong to the managed user list.";
    }
    {
      assertion = builtins.elem cfg.username cfg.inputAccessUsers && builtins.all (name: builtins.elem name users) cfg.inputAccessUsers;
      message = "my.inputAccessUsers must include my.username, and every entry must belong to the managed user list.";
    }
    {
      assertion = (cfg.solarLocation.latitude == null) == (cfg.solarLocation.longitude == null);
      message = "my.solarLocation.latitude and longitude must both be set or both omitted.";
    }
    {
      assertion = cfg.noDisplay || (cfg.desktopLayer != null && provided.desktopImplementationLoaded);
      message = "A graphical host must select and import a desktop implementation.";
    }
    {
      assertion = !cfg.noDisplay || !provided.desktopImplementationLoaded;
      message = "A headless host must not import a desktop implementation; set the host's static noDisplay binding.";
    }
    {
      assertion = cfg.noDisplay || builtins.elem cfg.defaultCompositor cfg.compositors;
      message = "my.compositors must include my.defaultCompositor.";
    }
    {
      assertion = cfg.noDisplay || lib.allUnique cfg.compositors;
      message = "my.compositors must not contain duplicate sessions.";
    }
    {
      assertion = cfg.noDisplay || builtins.all (name: builtins.elem name provided.compositorCandidates) cfg.compositors;
      message = "my.compositors must only contain sessions from [ ${lib.concatStringsSep ", " provided.compositorCandidates} ].";
    }
    {
      assertion = cfg.noDisplay || builtins.elem cfg.loginManager provided.loginManagerCandidates;
      message = "my.loginManager must be one of [ ${lib.concatStringsSep ", " provided.loginManagerCandidates} ].";
    }
    {
      assertion = cfg.noDisplay || (provided.compositorDisplayProtocol != null && provided.loginManagerDisplayProtocol != null);
      message = "The compositor and login manager must each declare a display protocol.";
    }
    {
      assertion = cfg.noDisplay || (provided.compositorDisplayProtocol != "auto" && provided.loginManagerDisplayProtocol != "auto");
      message = "'auto' can be only declared in config.my.displayProtocol.";
    }
    {
      assertion = cfg.noDisplay || provided.x11Monitor == null || builtins.hasAttr provided.x11Monitor provided.displayBindings;
      message = "provide.my.x11Monitor must name an entry in provide.my.displayBindings.";
    }
    {
      assertion = cfg.noDisplay || cfg.displayProtocol == "auto" || provided.compositorDisplayProtocol == cfg.displayProtocol;
      message = if cfg.noDisplay then "Host requires a display protocol." else "Host require ${cfg.displayProtocol} display protocol.";
    }
    {
      assertion = cfg.noDisplay || cfg.displayProtocol == "auto" || provided.loginManagerDisplayProtocol == cfg.displayProtocol;
      message = "Set config.my.displayProtocol to 'auto' to allow different display protocol with Compositor Layer.";
    }
  ];

  config.warnings = lib.optional
    (!cfg.noDisplay && builtins.any (protocol: protocol != null && !(builtins.elem protocol [ "auto" "wayland" "x11" ]))
      [ provided.compositorDisplayProtocol provided.loginManagerDisplayProtocol ])
    "Unknown display protocol, use on your own risk.";
}
