{ config, lib, ... }:

{
  imports = [
    ./howdy.nix
    ./niri/package.nix
    ./umbriel/gpu.nix
  ];

  my.compositors = lib.mkDefault [ "umbriel" "niri" ];

  home-manager.sharedModules = [ {
    programs.noctalia.settings.location.address = "赣州";
  } ] ++
    lib.optionals (builtins.elem "niri" config.my.compositors) [ ./niri/host.nix ]
    ++ lib.optionals (builtins.elem "umbriel" config.my.compositors) [
      ./umbriel/host.nix
      ./lockscreen.nix
    ];
}
