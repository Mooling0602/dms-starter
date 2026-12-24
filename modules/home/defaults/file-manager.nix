{ fileManager, lib, pkgs, ... }:

# Home-manager module for selecting a default file manager.

{
  config = lib.mkIf (!fileManager.useCustom) {
    # Use Dolphin from KDE as the default file explorer.
    home.packages = [ pkgs.kdePackages.dolphin ];
    xdg.mimeApps.defaultApplications = {
      "inode/directory" = [ "org.kde.dolphin.desktop" ];
    };
  };
}
