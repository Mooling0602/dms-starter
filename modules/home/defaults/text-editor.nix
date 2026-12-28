{ pkgs, ... }:

# Home-manager module for installing the default graphical text editor. MIME
# associations are declared in xdg.nix; terminal editors are configured
# separately.

{
  home.packages = [ pkgs.kdePackages.kate ];
}
