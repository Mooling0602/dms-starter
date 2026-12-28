{ fileManager, lib, pkgs, ... }:

# Home-manager module for installing the default file manager. Directory
# associations are declared in xdg.nix.

{
  config = lib.mkIf (!fileManager.useCustom) {
    # Use Dolphin from KDE as the default file explorer.
    home.packages = [ pkgs.kdePackages.dolphin ];
  };
}
