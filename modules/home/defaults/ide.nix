{ ... }:

# A nice IDE which is written by Rust.
# Let's use it to write some nix codes~
#
# Graphical IDE configuration. Terminal editors are configured separately.

{
  programs.zed-editor = {
    enable = true;
    mutableUserSettings = true;

    userSettings = {
      buffer_font_family = "Maple Mono NF CN";
      buffer_font_weight = 500;
      buffer_font_size = 15;
      ui_font_family = "Sarasa UI SC";
      ui_font_weight = 400;
      ui_font_size = 16;
    };
  };
}
