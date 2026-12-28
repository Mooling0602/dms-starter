{ ... }:

# Home-manager module for matching Zed to the Noctalia palette.
#
# The community "zed" template selected in shell.nix renders
# ~/.config/zed/themes/noctalia.json with Noctalia Dark and Noctalia Light.
# Shared editor preferences stay in modules/home/defaults/ide.nix, and Home
# Manager merges this desktop-specific theme into the same
# programs.zed-editor.userSettings option.

{
  programs.zed-editor.userSettings.theme = {
    # The XDG system appearance follows Noctalia's light and dark modes.
    mode = "system";
    light = "Noctalia Light";
    dark = "Noctalia Dark";
  };
}
