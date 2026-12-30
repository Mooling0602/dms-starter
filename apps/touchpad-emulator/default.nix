{ config, lib, pkgs, ... }:

# Touchscreen-as-touchpad emulator for the tablet's built-in panel. The
# mipad5 hardware module loads uinput, grants the input group access to it,
# and adds the owner to the input and uinput groups.
{
  environment.systemPackages = lib.optionals (!config.my.noDisplay) [
    (pkgs.callPackage ./package.nix { })
  ];
}
