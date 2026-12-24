{ config, lib, ... }:

{
  config = lib.mkIf (config.my.loginManager == "plasma-login-manager") {
    provide.my.loginManagerDisplayProtocol = "wayland";
    services.displayManager.plasma-login-manager.enable = true;
    security.pam.services.plasmalogin.howdy.enable = false;
  };
}
