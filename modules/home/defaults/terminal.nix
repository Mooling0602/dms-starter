{ ... }:

# Home-manager module for terminal emulators, has been imported by default.
#
# Desktop-independent terminal configuration: which terminals exist and how they
# look. Colour theming that depends on the running desktop session lives in the
# desktop module instead (e.g. modules/desktop/dms/terminal.nix).

{
  # Which terminal "open a terminal" means. xdg-terminal-exec resolves the
  # desktop entry from this list at launch time, so the keybinding can spawn it
  # instead of hardcoding a binary and the choice stays a declared default
  # rather than something buried in a bind. The keys match XDG_CURRENT_DESKTOP
  # case-insensitively and "default" is the fallback. It lands in
  # $XDG_CONFIG_HOME/xdg-terminals.list, which outranks the /etc/xdg and
  # XDG_DATA_DIRS locations; only a <desktop>-xdg-terminals.list in the same
  # directory would outrank it.
  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "kitty.desktop" ];
  };

  programs.alacritty = {
    enable = true;
    settings = {
      window = {
        decorations = "None";
        opacity = 0.6;
        padding = {
          x = 8;
          y = 4;
        };
      };
    };
  };

  programs.kitty = {
    enable = true;
    font = {
      name = "Maple Mono NF CN";
      size = 12;
    };
    settings = {
      background_opacity = 0.6;
      background_blur = 64;
      hide_window_decorations = "yes";
      confirm_os_window_close = 0;
    };
  };

  programs.ghostty = {
    enable = true;
    settings = {
      "font-family" = "Maple Mono NF CN";
      "font-size" = 12;
      "window-decoration" = false;
      "window-padding-x" = 12;
      "window-padding-y" = 12;
      "background-opacity" = 0.6;
      "background-blur-radius" = 32;
      "cursor-style" = "block";
      "cursor-style-blink" = true;
      "scrollback-limit" = 3023;
      "mouse-hide-while-typing" = true;
      "copy-on-select" = false;
      "confirm-close-surface" = false;
      "app-notifications" = "no-clipboard-copy,no-config-reload";
      "unfocused-split-opacity" = 0.7;
      "unfocused-split-fill" = "#44464f";
      "gtk-titlebar" = false;
      "gtk-single-instance" = true;
      "shell-integration" = "detect";
      "shell-integration-features" = "cursor,sudo,title,no-cursor";
      keybind = [
        "ctrl+shift+n=new_window"
        "ctrl+t=new_tab"
        "ctrl+plus=increase_font_size:1"
        "ctrl+minus=decrease_font_size:1"
        "ctrl+zero=reset_font_size"
        "shift+enter=text:\\n"
      ];
    };
  };
}
