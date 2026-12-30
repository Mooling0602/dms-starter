{ config, lib, hostname, pkgs, ... }:

let
  # Desktop implementation to load. Imports evaluate before config.
  desktop = "noctalia";
  noDisplay = false;
  desktopModules = import ../../modules/desktop/implementations.nix;
  hostDesktop = ./desktop/${desktop}/default.nix;
  optionalImports = import ../../utils/optional_import.nix;
in
{
  my.username = "mooling";
  my.hostname = hostname;
  my.desktopLayer = lib.mkIf (!noDisplay) desktop;
  my.noDisplay = noDisplay;
  my.locale = "zh_CN.UTF-8";

  # The 11-inch 1600x2560 panel is held in portrait by the hardware. Umbriel
  # rotates it by 270 degrees to landscape 2560x1600 and renders at 2x so the
  # tablet UI and touch targets match the laptop's 1.5x HiDPI experience.
  my.displayScale = lib.mkIf (!noDisplay) 2.0;
  provide.my.x11Monitor = lib.mkIf (!noDisplay) "main";
  provide.my.displayBindings = lib.mkIf (!noDisplay) {
    main = {
      output = "DSI-1";
      mode = "1600x2560@60.000";
      vrr = false;
      scale = 2.0;
      transform = 270;
    };
  };

  # Same location as the laptop so Noctalia's sunrise/sunset theme schedule
  # and the login screen switch together.
  my.solarLocation = {
    latitude = 25.70387;
    longitude = 115.34822;
  };

  imports =
    [
      ./hardware.nix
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
      ../../modules/system/polkit.nix
      desktopModules.${desktop}
    ]
    ++ optionalImports [
      ../../apps/firefox.nix
      ../../apps/touchpad-emulator/default.nix
    ]
    ++ lib.optionals (!noDisplay) (optionalImports [ ../../apps/clash-nyanpasu/default.nix ])
    ++ lib.optionals (!noDisplay && builtins.pathExists hostDesktop) [ hostDesktop ];

  networking.hostName = config.my.hostname;

  # Register the oo7 prompt helper without a second Secret Service provider.
  services.dbus.packages = lib.optionals (!noDisplay) [ pkgs.gcr_3 ];

  # Continue to pam_oo7 only after pam_unix accepts the password change.
  security.pam.services.passwd.rules.password.unix.control = lib.mkIf (!noDisplay) (lib.mkForce "requisite");

  system.stateVersion = "25.11";
}
