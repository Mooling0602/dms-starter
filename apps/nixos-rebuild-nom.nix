{ pkgs, ... }:

{
  home.packages = [
    pkgs.nix-output-monitor
    (pkgs.writeShellApplication {
      name = "nixos-rebuild-nom";
      runtimeInputs = [ pkgs.nix-output-monitor ];
      text = ''
        sudo nixos-rebuild "$@" |& nom
      '';
    })
  ];
}
