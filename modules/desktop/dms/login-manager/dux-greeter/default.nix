{ config, lib, ... }:

{
  config = lib.mkIf (config.my.loginManager == "dux-greeter") {
    provide.my.loginManagerDisplayProtocol = "wayland";
    services.displayManager.dux-greeter = {
      enable = true;
      compositor.name = "niri";
      configHome = "/home/${config.my.username}";
    };

    users.users.${config.my.username}.extraGroups = [ "dms-greeter" ];
  };
}
