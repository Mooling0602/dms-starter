{ config, lib, ... }:

{
  my = {
    defaultCompositor = "niri";
    loginManager = "dux-greeter";
  };

  home-manager.sharedModules = lib.optionals
    (builtins.elem "niri" config.my.compositors) [ ./niri-host.nix ];
}
