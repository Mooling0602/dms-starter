{ config, lib, ... }:

{
  my = {
    compositor = "niri";
    loginManager = "dux-greeter";
  };

  home-manager.sharedModules = lib.optionals
    (config.my.compositor == "niri") [ ./niri-host.nix ];
}
