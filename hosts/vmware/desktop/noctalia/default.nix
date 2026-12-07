{ config, lib, ... }:

{
  imports = [ ../../../../modules/desktop/noctalia ];

  my.noctalia = {
    compositor = "niri";
    loginManager = "dux-greeter";
  };

  home-manager.sharedModules = lib.optionals
    (config.my.noctalia.compositor == "niri") [ ./niri-host.nix ];
}
