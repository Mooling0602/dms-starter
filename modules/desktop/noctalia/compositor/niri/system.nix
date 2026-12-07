{ config, lib, ... }:

{
  config = lib.mkIf (config.my.noctalia.compositor == "niri") {
    programs.niri.enable = true;
    home-manager.sharedModules = [ ./home.nix ];
  };
}
