{ config, pkgs, hostname, ... }:

let
  # Desktop module in use, matching ./desktop/<desktop>/.
  # Must be a let binding: imports evaluate before config, so referring to
  # config.my.desktop here would recurse infinitely.
  # desktop = "dms-with-niri";
  # desktop = "kde-plasma";
  desktop = "noctalia";
in

{
  # Device identity, the only part that differs per host. flake.nix enumerates
  # host directories and injects the directory name; username and hostname are
  # declared here so other devices never conflict with this one.
  my.username = "mooling";
  my.hostname = hostname;
  my.desktop = desktop;
  # Matches the scale of the niri output block in
  # ./desktop/noctalia/niri-host.kdl and the Umbriel host TOML.
  my.displayScale = 1.5;

  # Ganzhou, Jiangxi. Shared by Noctalia's auto schedule and the login screen.
  my.solarLocation = {
    latitude = 25.70387;
    longitude = 115.34822;
  };

  imports = [
    ./hardware-configuration.nix
    ./gpu.nix
    # ./nix-builder.nix
    ./clash-verge-fix.nix
    ./smartd.nix
    ./steam-storage.nix
    ../../modules/optional/howdy.nix
    ../../modules/optional/obs.nix
    ../../modules/optional/gaming.nix
    ../../modules/optional/wine.nix
    ../../modules/system/config.nix
    ../../modules/system/i18n.nix
    ../../modules/system/fonts.nix
    ../../modules/system/networking.nix
    ../../modules/system/keyring.nix
    ../../modules/system/nix.nix
    ../../modules/system/packages.nix
    ../../modules/system/services.nix
    ../../modules/system/users.nix
    ../../modules/system/virtualisation.nix
    ../../modules/system/obs.nix
    ../../modules/system/polkit.nix
    ./desktop/${desktop}/default.nix
    # Switching desktop: change the let binding above and prepare
    # <host>/desktop/<new desktop>/.
  ];

  boot.loader = {
    efi.canTouchEfiVariables = true;
    systemd-boot.enable = true;
    systemd-boot.configurationLimit = 10;
  };

  # Emulate aarch64 via qemu-user + binfmt so Nix can build with
  # buildPlatform = aarch64 (native hash) and pull prebuilt aarch64
  # binaries from cache.nixos.org instead of locally cross-compiling.
  boot.binfmt = {
    emulatedSystems = [ "aarch64-linux" ];
    # Keep binfmt available for executing foreign binaries, while directing
    # aarch64 derivations to the native remote builder.
    addEmulatedSystemsToNixSandbox = false;
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # Firebat T5K uses the Clevo keyboard protocol supported by tuxedo-drivers.
  hardware.tuxedo-drivers.enable = true;
  boot.kernelModules = [ "tuxedo_keyboard" "clevo_acpi" ];

  boot.resumeDevice = "/dev/disk/by-uuid/a501b045-c049-49c5-bea8-bdb84e0651f1";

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
