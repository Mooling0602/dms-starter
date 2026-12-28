{ config, lib, pkgs, hostname, ... }:

let
  # Desktop implementation to load, with an optional host extension.
  # Must be a let binding: imports evaluate before config, so referring to
  # config.my.desktopLayer here would recurse infinitely.
  # desktop = "dms";
  # desktop = "kde-plasma";
  desktop = "noctalia";
  noDisplay = false;
  desktopModules = import ../../modules/desktop/implementations.nix;
  hostDesktop = ./desktop/${desktop}/default.nix;
  optionalImports = import ../../utils/optional_import.nix;
in

{
  # Device identity, the only part that differs per host. flake.nix enumerates
  # host directories and injects the directory name; username and hostname are
  # declared here so other devices never conflict with this one.
  my.username = "mooling";
  my.hostname = hostname;
  my.desktopLayer = lib.mkIf (!noDisplay) desktop;
  my.noDisplay = noDisplay;
  my.locale = "zh_CN.UTF-8";
  my.wine.enableFishOverrides = true;
  # Default scale for displays that do not set a per-monitor scale.
  my.displayScale = lib.mkIf (!noDisplay) 1.5;
  provide.my.x11Monitor = lib.mkIf (!noDisplay) "main";

  # The panel supports only 2560x1440@165.003 and 2560x1440@40.002. Keep these
  # hardware-specific output values in the host display binding.
  provide.my.displayBindings = lib.mkIf (!noDisplay) {
    main = {
      output = "eDP-1";
      mode = "2560x1440@165.003";
      vrr = true;
      scale = 1.5;
      transform = 0;
    };
  };

  # Ganzhou, Jiangxi. Shared by Noctalia's auto schedule and the login screen.
  my.solarLocation = {
    latitude = 25.70387;
    longitude = 115.34822;
  };

  imports =
    [
      ./hardware-configuration.nix
      ./boot.nix
      ./gpu.nix
      ./compositor-gpu.nix
      # ./nix-builder.nix
      ./smartd.nix
      ./steam-storage.nix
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
      ../../modules/optional/howdy.nix
      ../../modules/optional/virtualisation.nix
    ]
    ++ lib.optionals (!noDisplay) (
      [
        ./mihomo-bypass.nix
        ../../modules/system/polkit.nix
        desktopModules.${desktop}
      ]
      ++ optionalImports [
        ../../apps/clash-nyanpasu/default.nix
        ../../modules/optional/obs.nix
        ../../modules/optional/gaming.nix
        ../../modules/optional/wine.nix
      ]
    )
    ++ lib.optionals (!noDisplay && builtins.pathExists hostDesktop) [ hostDesktop ];

  zramSwap.enable = true;
  services.earlyoom.enable = true;

  networking.hostName = config.my.hostname;

  # Enable Wake-on-LAN (magic packet) on the Realtek wired NIC. NixOS turns
  # this into a systemd .link unit, which udev applies when the link comes up.
  networking.interfaces.enp3s0.wakeOnLan.enable = true;

  # NetworkManager applies Wake-on-LAN as well: 64 is the magic-packet flag.
  # The auto-created wired profile uses "default", so it picks up this global
  # value on every connection activation.
  networking.networkmanager.connectionConfig."ethernet.wake-on-lan" = 64;

  # Re-arm WoL before shutdown and suspend, so a link reset during runtime
  # cannot leave the NIC unarmed when the OS hands the hardware over.
  powerManagement.powerDownCommands = ''
    ${pkgs.ethtool}/bin/ethtool -s enp3s0 wol g || true
  '';

  services.howdy.settings.video.device_path =
    "/dev/v4l/by-id/usb-Sonix_Technology_Co.__Ltd._BisonCam_NB_Pro-video-index0";

  system.stateVersion = "27.05";
  # SSH key used for remote administration from the phone (u0_a299).
  # Kept declarative so a rebuild that regenerates
  # /etc/ssh/authorized_keys.d does not lock out key-based access.
  users.users.${config.my.username}.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ1t/wZ689xot4MnhmBCSOO1BYLbTJFa3gDHBzTDUPxb u0_a299@localhost"
  ];
}
