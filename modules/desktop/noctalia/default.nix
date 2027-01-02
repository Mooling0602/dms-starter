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
    my.defaultCompositor = lib.mkDefault "umbriel";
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

    home-manager.sharedModules = [ ./shell.nix ./xdg-portals.nix ];

    # Native session launchers publish XDG_CURRENT_DESKTOP and tear down
    # graphical-session.target on logout. Never start a compositor from a
    # portal request. Requisite checks the running service without pulling it in.
    systemd.user.services = let
      backend = name: {
        enableDefaultPath = false;
        unitConfig.ConditionEnvironment = "XDG_CURRENT_DESKTOP=${name}";
        requisite = [ "${name}.service" ];
        after = [ "${name}.service" ];
      };
    in {
      xdg-desktop-portal-gnome = lib.mkIf config.programs.niri.enable (backend "niri");
      xdg-desktop-portal-umbriel = lib.mkIf config.programs.umbriel.enable (backend "umbriel");
    };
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
