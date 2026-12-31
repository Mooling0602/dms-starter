{ config, lib, ... }:

{
  config = lib.mkIf (config.my.bootloader == "systemd-boot") {
    boot.loader.systemd-boot = {
      enable = true;
      configurationLimit = lib.mkDefault 10;
    };
  };
}
