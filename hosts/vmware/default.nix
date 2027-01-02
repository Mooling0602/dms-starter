{ config, hostname, lib, ... }:

let
  noDisplay = false;
  optionalImports = import ../../utils/optional_import.nix;
in

{
  # Device identity, the only part that differs per host. flake.nix enumerates
  # host directories and injects the directory name; username and hostname are
  # declared here so other devices never conflict with this one.
  my.username = "mooling";
  my.hostname = hostname;
  my.noDisplay = noDisplay;
  my.locale = "zh_CN.UTF-8";
  # Default scale for displays that do not set a per-monitor scale.
  my.displayScale = lib.mkIf (!noDisplay) 1.5;
  provide.my.x11Monitor = lib.mkIf (!noDisplay) "main";
  provide.my.displayBindings = lib.mkIf (!noDisplay) {
    main = {
      output = "Virtual-1";
      mode = "2048x1152@60.000";
      vrr = false;
      scale = 1.5;
      transform = 0;
    };
  };

  my.passwordlessSudo = true;

  # Boot straight into the user session; greetd falls back to the greeter
  # after logout.
  services.greetd.settings.initial_session = {
    command = "/run/current-system/sw/bin/niri-session";
    user = config.my.username;
  };

  imports =
    [
      ./hardware-configuration.nix
      ./boot.nix
      ../../definition
      ../../modules/system/i18n.nix
      ../../modules/system/fonts.nix
      ../../modules/system/networking.nix
      ../../modules/system/keyring.nix
      ../../modules/system/nix.nix
      ../../modules/system/packages.nix
      ../../modules/system/services.nix
      ../../modules/system/users.nix
    ]
    ++ optionalImports [
      ../../apps/firefox.nix
      ../../modules/optional/virtualisation.nix
    ]
    ++ lib.optionals (!noDisplay) (
      [
        ./mihomo-bypass.nix
        ../../modules/system/polkit.nix
        (import ../../modules/desktop/selection.nix {
          my.desktop = "noctalia";
          my.multipleDesktops = false;
        })
      ]
      ++ optionalImports [ ../../apps/clash-nyanpasu/default.nix ]
    );

  networking.hostName = config.my.hostname;

  system.stateVersion = "26.11";
}
