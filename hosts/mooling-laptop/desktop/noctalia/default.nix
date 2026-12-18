{ config, lib, ... }:

{
  imports = [
    ../../../../modules/desktop/noctalia
    ./keyboard-backlight-sync.nix
    ./howdy.nix
    ./niri-package.nix
    ./umbriel-gpu.nix
  ];

  home-manager.sharedModules = [ {
    programs.noctalia.settings.location.address = "赣州";
  } ] ++
    lib.optionals (config.my.noctalia.compositor == "niri") [ ./niri-host.nix ]
    ++ lib.optionals (config.my.noctalia.compositor == "umbriel") [
      ./umbriel-host.nix
      ./lockscreen.nix
    ];
}
