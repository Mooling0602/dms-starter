# Evaluate the DMS desktop layer without switching a system:
# nix eval --offline --impure --json --expr 'import ./tests/dms-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;
  system = "x86_64-linux";

  # The DMS desktop binding lives in a host's static imports, so build a minimal
  # graphical host that selects DMS directly. Reuse the VMware user profile to
  # keep the Home Manager tree identical to the real hosts without importing
  # the Noctalia desktop layer.
  dmsSystem = lib.nixosSystem {
    inherit system;
    specialArgs = {
      hostname = "vmware";
      inputs = flake.inputs;
    };
    modules = [
      flake.inputs.home-manager.nixosModules.home-manager
      ../modules/core.nix
      ../definition/default.nix
      ../modules/system/i18n.nix
      ../modules/system/fonts.nix
      ../modules/system/networking.nix
      ../modules/system/keyring.nix
      ../modules/system/nix.nix
      ../modules/system/packages.nix
      ../modules/system/services.nix
      ../modules/system/users.nix
      ../modules/system/polkit.nix
      ../modules/optional/howdy.nix
      ../modules/desktop/dms/system.nix
      {
        boot.loader.grub = {
          enable = true;
          devices = [ "/dev/null" ];
        };
        fileSystems."/" = {
          device = "/dev/null";
          fsType = "ext4";
        };
        my = {
          hostname = "vmware";
          username = "mooling";
          desktopLayer = "dms";
          compositor = "niri";
          loginManager = "dux-greeter";
          noDisplay = false;
          locale = "zh_CN.UTF-8";
        };
        provide.my = {
          x11Monitor = "main";
          displayBindings.main = {
            output = "Virtual-1";
            mode = "2048x1152@60.000";
          };
        };
        system.stateVersion = "27.05";
      }
    ];
  };

  c = dmsSystem.config;
  hm = c.home-manager.users.mooling;
  niriDms = hm.xdg.configFile."niri-config-dms";
  niriBase = hm.xdg.configFile."niri-config";
  binds = hm.programs.niri.settings.binds;
  seedScript = hm.home.activation.seedDmsSession.data;
  seedWith = latitude: longitude: (dmsSystem.extendModules {
    modules = [ { my.solarLocation = { inherit latitude longitude; }; } ];
  }).config.home-manager.users.mooling.home.activation.seedDmsSession.data;
  settings = hm.programs.dank-material-shell.settings;
  settingsFile = hm.xdg.configFile."dms/settings.json";
  declaredSettings = builtins.fromJSON (
    builtins.readFile ../modules/desktop/dms/theme-defaults/settings.json
  );
  sessionSeed = builtins.fromJSON (
    builtins.readFile ../modules/desktop/dms/theme-defaults/session.json
  );
  includeLines = builtins.concatStringsSep "\n" (
    [ "include optional=true \"hm.kdl\"" ]
    ++ map (name: "include optional=true \"dms/${name}.kdl\"") [
      "alttab"
      "animations"
      "binds"
      "colors"
      "cursor"
      "input"
      "layout"
      "outputs"
      "windowrules"
      "wpblur"
    ]
  );
  hasDmsHomeFile = prefix:
    builtins.any (entry: lib.hasPrefix prefix (entry.target or "")) (
      builtins.attrValues hm.xdg.configFile ++ builtins.attrValues hm.xdg.stateFile
    );
in
{
  niri-config =
    assert c.my.desktopLayer == "dms";
    assert c.provide.my.desktopImplementationLoaded;
    assert hm.programs.niri.package == c.programs.niri.package;
    assert hm.programs.niri.settings != null;
    assert !(hm.programs.niri.settings.debug ? render-drm-device);
    assert !(hasDmsHomeFile ".config/niri/dms/");
    assert hm.programs.niri.settings.input.keyboard.xkb.layout == "cn";
    assert binds."Mod+T".action.spawn == [ "xdg-terminal-exec" ];
    assert binds."Mod+Space".action.spawn == [ "dms" "ipc" "call" "spotlight" "toggle" ];
    assert binds."Mod+Alt+L".action.spawn == [ "dms" "ipc" "call" "lock" "lock" ];
    assert binds."Mod+Q".action ? close-window && !binds."Mod+Q".repeat;
    assert binds."Mod+Alt+G".action.spawn == [ "${hm.home.homeDirectory}/.local/bin/region-record" ];
    assert binds."Mod+Shift+X".action ? spawn-sh;
    assert binds.XF86AudioMute.allow-when-locked;
    assert lib.all (n: binds."Mod+${toString n}".action ? focus-workspace
      && binds."Mod+Shift+${toString n}".action ? move-column-to-workspace) (lib.range 1 9);
    assert builtins.length hm.programs.niri.settings.spawn-at-startup == 1;
    assert
      lib.hasInfix "/bin/xrdb -merge" (
        builtins.head hm.programs.niri.settings.spawn-at-startup
      ).sh;
    assert hm.programs.niri.settings.binds."Mod+Shift+Space".allow-inhibiting == false;
    assert
      builtins.any (arg: lib.hasSuffix "/bin/niri-input-portal" arg)
        hm.programs.niri.settings.binds."Mod+Shift+Space".action.spawn;
    assert
      builtins.elem "--release"
        hm.programs.niri.settings.binds."Mod+Shift+Space".action.spawn;
    assert hm.programs.niri.settings.layout.border.enable;
    assert hm.programs.niri.settings.cursor.theme == hm.home.pointerCursor.name;
    assert hm.programs.niri.settings.cursor.size == hm.home.pointerCursor.size;
    assert niriBase.target == ".config/niri/hm.kdl";
    assert niriDms.target == ".config/niri/config.kdl";
    assert lib.hasPrefix includeLines niriDms.text;
    assert lib.hasSuffix "layout { border { on; }; }\n" niriDms.text;
    assert hm.programs.dank-material-shell.niri.enableSpawn == false;
    assert hm.programs.dank-material-shell.niri.enableKeybinds == false;
    assert hm.programs.dank-material-shell.niri.includes.enable;
    assert hm.programs.dank-material-shell.niri.includes.override;
    assert hm.programs.dank-material-shell.niri.includes.originalFileName == "hm";
    assert builtins.all (
      a: a.assertion
    ) (c.assertions ++ hm.assertions);
    true;

  qt6ct-writable =
    assert hm.qt.qt6ctSettings == null;
    assert !(hasDmsHomeFile ".config/qt6ct/qt6ct.conf");
    assert hm.home.activation.restoreWritableQt6ct.after == [ "linkGeneration" ];
    assert !(hm.home.activation ? saveWritableQt6ct);
    true;

  settings-file =
    assert settings == declaredSettings;
    assert settingsFile.target == ".config/dms/settings.json";
    assert lib.hasPrefix "${builtins.storeDir}/" (toString settingsFile.source);
    assert !settingsFile.force && !hm.home.overwriteBackup;
    assert !(hasDmsHomeFile ".config/dms/config.d/");
    assert !(lib.hasInfix "/dms/config.d/" seedScript);
    assert lib.any (package: lib.getName package == "matugen") hm.home.packages;
    assert settings.currentThemeCategory == "dynamic";
    assert settings.currentThemeName == "dynamic";
    assert settings.generateThemeAtStartup;
    assert settings.runDmsMatugenTemplates;
    assert settings.syncModeWithPortal == false;
    assert settings.fontFamily == "Sarasa UI SC";
    assert settings.monoFontFamily == "Maple Mono NF CN";
    assert settings.displayFontFamily == "Sarasa UI SC";
    assert settings.iconThemeDark == "Tela-dark";
    assert settings.iconThemeLight == "Tela-light";
    assert settings.iconThemePerMode;
    true;

  session-seed =
    assert hm.programs.dank-material-shell.session == { };
    assert !(hasDmsHomeFile ".local/state/dms/");
    assert builtins.hasAttr ".local/share/wallpapers/wallpaper-dark.png" hm.home.file;
    assert builtins.hasAttr ".local/share/wallpapers/wallpaper-light.png" hm.home.file;
    assert lib.hasInfix "${hm.xdg.stateHome}/dms/session.json" seedScript;
    assert lib.hasInfix ''[ ! -e "$dms_session_seed" ]'' seedScript;
    assert lib.hasInfix ''[ ! -L "$dms_session_seed" ]'' seedScript;
    assert lib.hasInfix "install -D -m 0600" seedScript;
    assert !(lib.hasInfix "fill-solar-location.py" seedScript);
    assert lib.hasInfix "fill-solar-location.py" (seedWith 25.0 115.0);
    assert !(lib.hasInfix "fill-solar-location.py" (seedWith 0.0 115.0));
    assert sessionSeed.isLightMode == false;
    assert sessionSeed.perModeWallpaper;
    assert sessionSeed.wallpaperPath == "@HOME@/.local/share/wallpapers/wallpaper-dark.png";
    assert sessionSeed.wallpaperPathDark == "@HOME@/.local/share/wallpapers/wallpaper-dark.png";
    assert sessionSeed.wallpaperPathLight == "@HOME@/.local/share/wallpapers/wallpaper-light.png";
    true;
}
