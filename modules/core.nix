# Global wiring shared by every host, injected by flake.nix alongside
# ./hosts/<hostname>: the nixpkgs overlay set and the Home Manager bridge.
# Device identity stays in hosts/<host>/default.nix; anything desktop
# specific belongs in modules/desktop/<name>/ instead.

{ config, inputs, hostname, lib, ... }:

let
  requestedUsers = if config.my.userlist == [ ] then [ config.my.username ] else config.my.userlist;
  usernames = builtins.filter (username: username != "root") requestedUsers;

  x11Monitor = config.provide.my.x11Monitor;
  x11Binding =
    if x11Monitor != null && builtins.hasAttr x11Monitor config.provide.my.displayBindings
    then config.provide.my.displayBindings.${x11Monitor}
    else null;
  x11DisplayScale =
    if x11Binding != null && x11Binding.scale != null
    then x11Binding.scale
    else config.my.displayScale;
in

{
  nixpkgs.overlays = import ../overlays { inherit inputs; };

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";

  home-manager.users = lib.genAttrs usernames (username: {
    imports = [
      (import ./home { inherit username hostname; inherit (config.my) noDisplay; })
    ];

    _module.args.username = username;
  });

  home-manager.extraSpecialArgs = inputs // {
    inherit hostname;
    inherit (config.my) fileManager locale noDisplay;
    inherit x11DisplayScale;
    # Shared with the desktop layer's [location] table and with the login screen,
    # so both cross sunrise/sunset at the same moment.
    inherit (config.my) solarLocation;
  };
}
