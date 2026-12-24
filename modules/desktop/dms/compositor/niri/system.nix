{ config, lib, ... }:

{
  config = lib.mkIf (config.my.compositor == "niri") {
    provide.my.compositorDisplayProtocol = "wayland";
    programs.niri.enable = true;
    home-manager.sharedModules = [ ./home.nix ];
  };
}
