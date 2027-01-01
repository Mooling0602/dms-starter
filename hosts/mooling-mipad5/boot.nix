{ pkgs, ... }:

let
  # Same Android dualboot EFI assets as the existing nabu boot configuration.
  dualboot = pkgs.fetchFromGitHub {
    owner = "hybrid-orbital";
    repo = "nabu_fedora_packages";
    rev = "cee0eec4d4f8681bf6fe423ff51904a649340ecd";
    hash = "sha256-o0Kv7VIaMwT4CsnxnYJZ11ZQ7iTumdcoTta1oJBujlI=";
  };
  efiFiles = "${dualboot}/nabu-fedora-dualboot-efi/boot/efi/EFI";
in
{
  imports = [ ../../modules/system/bootloader ];
  my.bootloader = "systemd-boot";

  # == Filesystems ===========================================================
  # Match the current tablet layout: UFS root on the `linux` partition and the
  # ESP on `esp`.
  fileSystems."/" = {
    device = "/dev/disk/by-partlabel/linux";
    fsType = "ext4";
    options = [
      "rw"
      "errors=remount-ro"
      "x-systemd.growfs"
    ];
  };

  fileSystems."/boot/efi" = {
    device = "/dev/disk/by-partlabel/esp";
    fsType = "vfat";
    options = [
      "fmask=0022"
      "dmask=0022"
    ];
  };

  # == Boot loader ===========================================================
  # systemd-boot owns the ESP, installs the kernel, initrd and DTB and offers
  # the native NixOS generation menu. Project Aloha has no usable NVRAM boot
  # variables, so rely on the removable fallback path /EFI/BOOT/BOOTAA64.EFI.
  boot.loader.efi = {
    efiSysMountPoint = "/boot/efi";
    canTouchEfiVariables = false;
  };

  boot.loader.systemd-boot = {
    installDeviceTree = true;
    extraFiles = {
      "EFI/systemd/drivers/GopRotate_aa64.efi" = "${efiFiles}/BOOT/drivers_aa64/GopRotate_aa64.efi";
      "EFI/Android/Reboot2Android.efi" = "${efiFiles}/Android/Reboot2Android.efi";
    };
    extraEntries."android.conf" = ''
      title Android
      efi /EFI/Android/Reboot2Android.efi
      sort-key o_android
    '';
  };

  boot.loader.timeout = 5;

  # == Initrd ================================================================
  # The board profile selects the kernel's DTB and adds early GPU firmware.
  # UFS, MSM, the panel and the backlight are built into the board kernel.
  boot.initrd.systemd.tpm2.enable = false;
  systemd.tpm2.enable = false;

  # == Kernel command line and diagnostics ==================================
  boot.consoleLogLevel = 7;
  boot.plymouth.enable = false;
  boot.kernelParams = [
    "rw"
    "systemd.gpt_auto=no"
    "cryptomgr.notests"
    "mem_sleep_default=s2idle"
    "console=tty0"
    "fbcon=rotate:1"
    "efi=debug"
    "printk.time=1"
    "log_buf_len=4M"
    "consoleblank=0"
    "systemd.show_status=yes"
    "systemd.log_level=info"
  ];

  services.journald.settings.Journal = {
    Storage = "persistent";
    SystemMaxUse = "256M";
    RuntimeMaxUse = "64M";
    SyncIntervalSec = "30s";
  };
}
