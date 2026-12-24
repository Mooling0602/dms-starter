{ config, lib, ... }:

{
  imports = [
    ./howdy.nix
    ./niri/package.nix
    ./umbriel/gpu.nix
  ];

  home-manager.sharedModules = [ {
    programs.noctalia.settings.location.address = "赣州";
  } ] ++
    lib.optionals (config.my.compositor == "niri") [ ./niri/host.nix ]
    ++ lib.optionals (config.my.compositor == "umbriel") [
      ./umbriel/host.nix
      ./lockscreen.nix
    ];
}
