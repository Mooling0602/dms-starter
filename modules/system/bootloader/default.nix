{ config, ... }:

{
  imports = [ ./systemd-boot ./grub ];

  # Select one installer, not a migration or removal of the previous one.
  assertions = [ {
    assertion = config.system.boot.loader.id == config.my.bootloader;
    message = "The active NixOS bootloader must match my.bootloader.";
  } ];
}
