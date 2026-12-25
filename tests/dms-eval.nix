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
  seedScript = hm.home.activation.seedDmsTheme.data;
  settingsSeed = builtins.fromJSON (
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

  theme-seed =
    assert hm.programs.dank-material-shell.settings == { };
    assert hm.programs.dank-material-shell.session == { };
    assert !(hasDmsHomeFile ".config/dms/");
    assert !(hasDmsHomeFile ".local/state/dms/");
    assert builtins.hasAttr ".local/share/wallpapers/wallpaper-dark.png" hm.home.file;
    assert lib.any (package: lib.getName package == "matugen") hm.home.packages;
    assert lib.hasInfix "/.config/dms/config.d/00-nixos.json" seedScript;
    assert lib.hasInfix "/.local/state/dms/session.json" seedScript;
    assert lib.hasInfix ''if [ ! -e "$dms_settings_seed" ]'' seedScript;
    assert lib.hasInfix ''if [ ! -e "$dms_session_seed" ]'' seedScript;
    assert lib.hasInfix "install -D -m 0644" seedScript;
    assert settingsSeed.currentThemeCategory == "dynamic";
    assert settingsSeed.currentThemeName == "dynamic";
    assert settingsSeed.generateThemeAtStartup;
    assert settingsSeed.runDmsMatugenTemplates;
    assert settingsSeed.syncModeWithPortal == false;
    assert settingsSeed.fontFamily == "Sarasa UI SC";
    assert settingsSeed.monoFontFamily == "Maple Mono NF CN";
    assert settingsSeed.displayFontFamily == "Sarasa UI SC";
    assert settingsSeed.iconThemeDark == "Tela-dark";
    assert settingsSeed.iconThemeLight == "Tela-light";
    assert settingsSeed.iconThemePerMode;
    assert sessionSeed.isLightMode == false;
    assert sessionSeed.perModeWallpaper;
    assert sessionSeed.wallpaperPath == "@HOME@/.local/share/wallpapers/wallpaper-dark.png";
    assert sessionSeed.wallpaperPathDark == "@HOME@/.local/share/wallpapers/wallpaper-dark.png";
    assert sessionSeed.wallpaperPathLight == "@HOME@/.local/share/wallpapers/wallpaper-light.png";
    true;
}
