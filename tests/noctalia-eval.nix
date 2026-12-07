# Evaluate without switching a system:
# nix eval --offline --impure --json --expr 'import ./tests/noctalia-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;
  test = compositor: loginManager:
    let
      system = flake.nixosConfigurations.vmware.extendModules {
        modules = [ {
          my.noctalia.compositor = lib.mkForce compositor;
          my.noctalia.loginManager = lib.mkForce loginManager;
        } ];
      };
      c = system.config;
      hm = c.home-manager.users.${c.my.username};
      settings = hm.programs.noctalia.settings;
    in
    assert c.my.solarLocation.latitude == null;
    assert c.my.solarLocation.longitude == null;
    assert settings.theme.mode == "dark";
    assert c.programs.umbriel.enable == (compositor == "umbriel");
    assert c.programs.niri.enable == (compositor == "niri" || loginManager == "dux-greeter");
    assert c.services.displayManager.noctalia-greeter.enable == (loginManager == "noctalia-greeter");
    assert c.services.displayManager.dux-greeter.enable == (loginManager == "dux-greeter");
    assert compositor != "umbriel" || loginManager != "dux-greeter" || c.services.displayManager.defaultSession == "umbriel";
    assert builtins.hasAttr "niri/config.kdl" hm.xdg.configFile == (compositor == "niri");
    assert !(builtins.hasAttr "niri-noctalia/config.kdl" hm.xdg.configFile);
    assert compositor != "niri" || !(builtins.hasAttr "NIRI_CONFIG" c.systemd.user.services.niri.environment);
    assert compositor != "niri" || settings.theme.templates.user.niri-colors.output_path == "$XDG_CONFIG_HOME/niri/noctalia.kdl";
    assert builtins.hasAttr "umbriel/config.toml" hm.xdg.configFile == (compositor == "umbriel");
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
}
