{ config, lib, pkgs, ... }:

{
  imports = [ ../../modules/system/bootloader ];

  my.bootloader = "systemd-boot";
  boot.loader.efi.canTouchEfiVariables = lib.mkIf (config.my.bootloader == "systemd-boot") true;
  boot.loader.grub.efiSupport = lib.mkIf (config.my.bootloader == "grub") true;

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
  # Enable Intel GuC submission for the integrated GPU.
  boot.kernelParams = [ "i915.enable_guc=3" ];

  # Firebat T5K uses the Clevo keyboard protocol supported by tuxedo-drivers.
  hardware.tuxedo-drivers.enable = true;
  boot.kernelModules = [ "tuxedo_keyboard" "clevo_acpi" ];

  boot.resumeDevice = "/dev/disk/by-uuid/a501b045-c049-49c5-bea8-bdb84e0651f1";
}
