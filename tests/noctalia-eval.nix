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
    assert c.programs.umbriel.enable == (compositor == "umbriel");
    assert builtins.elem "https://noctalia.cachix.org" c.nix.settings.extra-substituters == (compositor == "umbriel");
    assert compositor != "umbriel" || c.programs.umbriel.package.drvPath == upstream.default.drvPath;
    assert compositor != "umbriel" || c.programs.umbriel.portalPackage.drvPath == upstream.xdg-desktop-portal-umbriel.drvPath;
    assert compositor != "umbriel" || builtins.elem upstream.default c.home-manager.extraSpecialArgs.umbrielConfigFile.nativeBuildInputs;
    assert c.programs.niri.enable == (compositor == "niri" || loginManager == "dux-greeter");
    assert c.services.displayManager.noctalia-greeter.enable == (loginManager == "noctalia-greeter");
    assert c.services.displayManager.dux-greeter.enable == (loginManager == "dux-greeter");
    assert c.provide.my.compositorCandidates == [ "umbriel" "niri" ];
    assert c.provide.my.loginManagerCandidates == [ "noctalia-greeter" "dux-greeter" ];
    assert c.provide.my.displayBindings.main.scale == 1.5;
    assert c.provide.my.displayBindings.main.transform == 0;
    assert c.provide.my.x11Monitor == "main";
    assert hm.xresources.properties."Xft.dpi" == 144;
    assert compositor != "umbriel" || loginManager != "dux-greeter" || c.services.displayManager.defaultSession == "umbriel";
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
    assert rejected unsupportedCompositor "my.compositor must be one of [ umbriel, niri ].";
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
