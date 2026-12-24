{ config, lib, ... }:

{
  config = lib.mkIf (config.my.compositor == "kwin") {
    provide.my.compositorDisplayProtocol = "wayland";
    services.desktopManager.plasma6.enable = true;
  };
}
