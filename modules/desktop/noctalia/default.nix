{ config, lib, ... }:

let
  desktopName = baseNameOf ./.;
in
{
  # Imports stay static: module options are available only after import resolution.
  imports = [
    ./compositor/niri/system.nix
    ./compositor/umbriel/system.nix
    ./login-manager/system.nix
  ];

  options.my.noctalia = {
    compositor = lib.mkOption {
      type = lib.types.enum [ "umbriel" "niri" ];
      default = "umbriel";
      description = "Compositor used by the Noctalia desktop.";
    };
    loginManager = lib.mkOption {
      type = lib.types.enum [ "noctalia-greeter" "dux-greeter" ];
      default = "noctalia-greeter";
      description = "Login manager used by the Noctalia desktop.";
    };
  };

  config = {
    my.desktopImplementationLoaded = true;
    assertions = [ {
      assertion = config.my.desktop == desktopName;
      message = "my.desktop must match the imported desktop implementation ${desktopName}.";
    } ];

    home-manager.sharedModules = [ ./shell.nix ];
    xdg.sounds.enable = true;

    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
          if (action.id == "org.freedesktop.policykit.exec" &&
              subject.isInGroup("wheel") && subject.local) {
              var program = action.lookup("program");
              if (program && program.indexOf("-gpu-screen-recorder-") !== -1) {
                  return polkit.Result.YES;
              }
          }
      });
    '';
  };
}
