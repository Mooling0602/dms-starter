# Evaluate without switching a system:
# nix eval --offline --impure --json --expr 'import ./tests/noctalia-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;
  test = compositor: loginManager:
    let
      system = flake.nixosConfigurations.vmware.extendModules {
        modules = [ {
          my.compositor = lib.mkForce compositor;
          my.loginManager = lib.mkForce loginManager;
        } ];
      };
      c = system.config;
      upstream = flake.inputs.umbriel.packages.${system.pkgs.stdenv.hostPlatform.system};
      hm = c.home-manager.users.${c.my.username};
      settings = hm.programs.noctalia.settings;
    in
    assert c.my.solarLocation.latitude == null;
    assert c.my.solarLocation.longitude == null;
    assert settings.theme.mode == "dark";
    assert hm.qt.qt6ctSettings.Appearance.color_scheme_path == "${hm.xdg.dataHome}/color-schemes/noctalia.colors";
    assert hm.xdg.configFile."qt6ct/qt6ct.conf".force;
    assert hm.home.activation.saveWritableQt6ct.before == [ "linkGeneration" ];
    assert !(hm.home.activation ? restoreWritableQt6ct);
    assert !hm.home.overwriteBackup;
    assert c.programs.umbriel.enable == (compositor == "umbriel");
    assert builtins.elem "https://noctalia.cachix.org" c.nix.settings.extra-substituters == (compositor == "umbriel");
    assert compositor != "umbriel" || c.programs.umbriel.package.drvPath == upstream.default.drvPath;
    assert compositor != "umbriel" || c.programs.umbriel.portalPackage.drvPath == upstream.xdg-desktop-portal-umbriel.drvPath;
    assert compositor != "umbriel" || builtins.elem upstream.default c.home-manager.extraSpecialArgs.umbrielConfigFile.nativeBuildInputs;
    assert c.programs.niri.enable == (compositor == "niri" || loginManager == "dux-greeter");
    assert c.services.displayManager.noctalia-greeter.enable == (loginManager == "noctalia-greeter");
    assert c.services.displayManager.dux-greeter.enable == (loginManager == "dux-greeter");
    assert c.provide.my.compositorCandidates == [ "umbriel" "niri" ];
    # The legacy option must still select one session on single-session hosts.
    assert c.my.defaultCompositor == compositor && c.my.compositors == [ compositor ];
    assert c.services.displayManager.sessionData.sessionNames == [ compositor ];
    assert c.services.displayManager.defaultSession == compositor;
    assert builtins.attrNames hm.xdg.portal.config == [ "common" compositor ];
    assert (hm.systemd.user.services ? niri-input-portal) == (compositor == "niri");
    assert c.provide.my.loginManagerCandidates == [ "noctalia-greeter" "dux-greeter" ];
    assert c.provide.my.displayBindings.main.scale == 1.5;
    assert c.provide.my.displayBindings.main.transform == 0;
    assert c.provide.my.x11Monitor == "main";
    assert hm.xresources.properties."Xft.dpi" == 144;
    assert builtins.hasAttr "niri/config.kdl" hm.xdg.configFile == (compositor == "niri");
    assert builtins.hasAttr "niri/outputs.kdl" hm.xdg.configFile == (compositor == "niri");
    assert !(builtins.hasAttr "niri-noctalia/config.kdl" hm.xdg.configFile);
    assert compositor != "niri" || !(builtins.hasAttr "NIRI_CONFIG" c.systemd.user.services.niri.environment);
    assert compositor != "niri" || settings.theme.templates.user.niri-colors.output_path == "$XDG_CONFIG_HOME/niri/noctalia.kdl";
    assert builtins.elem "zed" settings.theme.templates.community_ids;
    assert hm.programs.zed-editor.enable;
    assert hm.programs.zed-editor.userSettings.theme == {
      mode = "system";
      light = "Noctalia Light";
      dark = "Noctalia Dark";
    };
    assert hm.programs.zed-editor.userSettings.buffer_font_family == "Maple Mono NF CN";
    assert builtins.hasAttr "umbriel/config.toml" hm.xdg.configFile == (compositor == "umbriel");
    assert builtins.hasAttr "umbriel/outputs.toml" hm.xdg.configFile == (compositor == "umbriel");
    assert builtins.hasAttr "niri-colors" settings.theme.templates.user == (compositor == "niri");
    assert builtins.hasAttr "umbriel-colors" settings.theme.templates.user == (compositor == "umbriel");
    c.system.build.toplevel.drvPath;
  both = defaultCompositor: loginManager:
    let
      c = (flake.nixosConfigurations.vmware.extendModules {
        modules = [ {
          my.defaultCompositor = lib.mkForce defaultCompositor;
          my.compositors = [ "umbriel" "niri" ];
          my.loginManager = lib.mkForce loginManager;
        } ];
      }).config;
      dm = c.services.displayManager;
      hm = c.home-manager.users.${c.my.username};
      portals = hm.xdg.portal.config;
      route = session: interface: portals.${session}."org.freedesktop.impl.portal.${interface}";
      backend = service: compositor:
        let unit = c.systemd.user.services.${service}; in
        unit.unitConfig.ConditionEnvironment == "XDG_CURRENT_DESKTOP=${compositor}"
        && unit.requisite == [ "${compositor}.service" ] && unit.wantedBy == [ ];
      input = hm.systemd.user.services.niri-input-portal;
    in
    assert lib.sort builtins.lessThan dm.sessionData.sessionNames == [ "niri" "umbriel" ];
    assert dm.defaultSession == defaultCompositor;
    assert loginManager != "noctalia-greeter" || dm.noctalia-greeter.extraArgs ==
      [ "--" "--session" (if defaultCompositor == "umbriel" then "Umbriel" else "niri") ];
    assert c.programs.niri.enable && c.programs.umbriel.enable;
    assert hm.xdg.configFile ? "niri/config.kdl" && hm.xdg.configFile ? "umbriel/config.toml";
    assert hm.programs.noctalia.settings.theme.templates.user ? niri-colors;
    assert hm.programs.noctalia.settings.theme.templates.user ? umbriel-colors;
    assert builtins.attrNames portals == [ "common" "niri" "umbriel" ];
    assert !(portals.common ? "org.freedesktop.impl.portal.ScreenCast");
    assert !(portals.common ? "org.freedesktop.impl.portal.InputCapture");
    assert builtins.all (name: route name "FileChooser" == "kde" && route name "Settings" == "gtk"
      && route name "Secret" == "oo7-portal") (builtins.attrNames portals);
    assert builtins.all (name: route "umbriel" name == "umbriel")
      [ "InputCapture" "GlobalShortcuts" "ScreenCast" "Screenshot" ];
    assert route "umbriel" "Clipboard" == "none" && route "umbriel" "RemoteDesktop" == "none";
    assert builtins.all (name: route "niri" name == "gnome") [ "ScreenCast" "Screenshot" "RemoteDesktop" ];
    assert route "niri" "Clipboard" == "niri-input" && route "niri" "InputCapture" == "niri-input";
    assert backend "xdg-desktop-portal-gnome" "niri" && backend "xdg-desktop-portal-umbriel" "umbriel";
    assert input.Unit.ConditionEnvironment == "XDG_CURRENT_DESKTOP=niri";
    assert input.Unit.Requisite == [ "niri.service" ] && !(input ? Install.WantedBy);
    assert input.Unit.PartOf == [ "graphical-session.target" ];
    assert hm.systemd.user.services.noctalia.Unit.PartOf == [ "graphical-session.target" ];
    assert c.systemd.user.services.niri.wantedBy == [ ] && c.systemd.user.services.umbriel.wantedBy == [ ];
    c.system.build.toplevel.drvPath;
  sessions = names: flake.nixosConfigurations.vmware.extendModules {
    modules = [ { my.compositors = names; } ];
  };
  withCoordinates = flake.nixosConfigurations.vmware.extendModules {
    modules = [ { my.solarLocation = { latitude = 25.0; longitude = 115.0; }; } ];
  };
  coordinateSettings = withCoordinates.config.home-manager.users.mooling.programs.noctalia.settings;
  partialCoordinates = flake.nixosConfigurations.vmware.extendModules {
    modules = [ { my.solarLocation.latitude = 25.0; } ];
  };
  unsupportedProtocol = flake.nixosConfigurations.vmware.extendModules {
    modules = [ { my.displayProtocol = lib.mkForce "x11"; } ];
  };
  unsupportedCompositor = flake.nixosConfigurations.vmware.extendModules {
    modules = [ { my.compositor = lib.mkForce "unknown"; } ];
  };
  unsupportedLoginManager = flake.nixosConfigurations.vmware.extendModules {
    modules = [ { my.loginManager = lib.mkForce "unknown"; } ];
  };
  invalidX11Monitor = flake.nixosConfigurations.vmware.extendModules {
    modules = [ { provide.my.x11Monitor = lib.mkForce "missing"; } ];
  };
  scaledX11Monitor = flake.nixosConfigurations.vmware.extendModules {
    modules = [ { provide.my.displayBindings.main.scale = lib.mkForce 2.0; } ];
  };
  rejected = system: message:
    builtins.any (a: !a.assertion && a.message == message) system.config.assertions;
in
{
  niri-noctalia = test "niri" "noctalia-greeter";
  niri-dux = test "niri" "dux-greeter";
  umbriel-noctalia = test "umbriel" "noctalia-greeter";
  umbriel-dux = test "umbriel" "dux-greeter";
  both-default-umbriel = both "umbriel" "noctalia-greeter";
  both-default-niri = both "niri" "noctalia-greeter";
  both-dux = both "umbriel" "dux-greeter";
  invalid-sessions-rejected =
    assert rejected (sessions [ ]) "my.compositors must include my.defaultCompositor.";
    assert rejected (sessions [ "umbriel" ]) "my.compositors must include my.defaultCompositor.";
    assert rejected (sessions [ "niri" "niri" ]) "my.compositors must not contain duplicate sessions.";
    assert rejected (sessions [ "niri" "kwin" ]) "my.compositors must only contain sessions from [ umbriel, niri ].";
    true;
  coordinates =
    assert coordinateSettings.theme.mode == "auto";
    assert coordinateSettings.location.latitude == 25.0;
    assert coordinateSettings.location.longitude == 115.0;
    withCoordinates.config.system.build.toplevel.drvPath;
  incomplete-coordinates-rejected =
    assert builtins.any (a: !a.assertion && a.message == "my.solarLocation.latitude and longitude must both be set or both omitted.") partialCoordinates.config.assertions;
    true;
  unsupported-protocol-rejected =
    assert rejected unsupportedProtocol "Host require x11 display protocol.";
    assert rejected unsupportedProtocol "Set config.my.displayProtocol to 'auto' to allow different display protocol with Compositor Layer.";
    true;
  unsupported-compositor-rejected =
    assert rejected unsupportedCompositor "my.compositors must only contain sessions from [ umbriel, niri ].";
    true;
  unsupported-login-manager-rejected =
    assert rejected unsupportedLoginManager "my.loginManager must be one of [ noctalia-greeter, dux-greeter ].";
    true;
  invalid-x11-monitor-rejected =
    assert rejected invalidX11Monitor "provide.my.x11Monitor must name an entry in provide.my.displayBindings.";
    true;
  x11-dpi-follows-binding =
    assert scaledX11Monitor.config.home-manager.users.mooling.xresources.properties."Xft.dpi" == 192;
    true;
}
