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

  config = {
    my.compositor = lib.mkDefault "umbriel";
    my.loginManager = lib.mkDefault "noctalia-greeter";
    provide.my.compositorCandidates = [ "umbriel" "niri" ];
    provide.my.loginManagerCandidates = [ "noctalia-greeter" "dux-greeter" ];
    provide.my.desktopImplementationLoaded = true;
    assertions = [
      {
        assertion = config.my.desktopLayer == desktopName;
        message = "my.desktopLayer must match the imported desktop implementation ${desktopName}.";
      }
    ];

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
