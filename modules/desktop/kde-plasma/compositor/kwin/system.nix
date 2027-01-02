{ config, lib, ... }:

{
  config = lib.mkIf (builtins.elem "kwin" config.my.compositors) {
    provide.my.compositorDisplayProtocol = "wayland";
    services.desktopManager.plasma6.enable = true;
  };
}
