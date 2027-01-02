{ config, lib, ... }:

{
  config = lib.mkIf (builtins.elem "niri" config.my.compositors) {
    provide.my.compositorDisplayProtocol = "wayland";
    programs.niri.enable = true;
    # Share the NixOS-selected Niri package with the Home Manager side. The
    # niri-flake Home Manager module otherwise defaults to its own older Niri,
    # which is incompatible with this nixpkgs' libdisplay-info.
    home-manager.extraSpecialArgs.dmsNiriPackage = config.programs.niri.package;
    home-manager.sharedModules = [ ./home.nix ];
  };
}
