{ config, lib, ... }:

{
  imports = [
    ./default.nix
    ./dux-greeter/default.nix
  ];

  # NixOS otherwise prefers Niri whenever it is installed, even for Dux alone.
  services.displayManager.defaultSession = lib.mkOverride 900 config.my.defaultCompositor;
}
