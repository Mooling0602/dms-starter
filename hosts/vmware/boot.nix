{ ... }:

{
  imports = [ ../../modules/system/bootloader ];
  my.bootloader = "grub";
  boot.loader.grub.device = "/dev/sda";
}
