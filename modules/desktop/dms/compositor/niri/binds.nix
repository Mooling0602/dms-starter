{ config, lib, ... }:

let
  # Declare defaults independently of the user's editable DMS fragments.
  bind = name: { action.${name} = [ ]; };
  ipc = args: { action.spawn = [ "dms" "ipc" "call" ] ++ args; };
  shell = title: args: (ipc args) // { hotkey-overlay.title = title; };
  media = args: (ipc args) // { allow-when-locked = true; };
  wheel = name: (bind name) // { cooldown-ms = 150; };
  once = name: (bind name) // { repeat = false; };
  workspaces = lib.mergeAttrsList (map (n: {
    "Mod+${toString n}".action.focus-workspace = n;
    "Mod+Shift+${toString n}".action.move-column-to-workspace = n;
  }) (lib.range 1 9));
  directions = lib.mergeAttrsList (lib.mapAttrsToList (key: dir: {
    "Mod+Ctrl+${key}" = bind "focus-monitor-${dir}";
    "Mod+Shift+Ctrl+${key}" = bind "move-column-to-monitor-${dir}";
    "Mod+Shift+${key}" = bind (if dir == "up" || dir == "down"
      then "move-window-${dir}" else "move-column-${dir}");
  }) {
    H = "left"; J = "down"; K = "up"; L = "right";
    Left = "left"; Right = "right";
  });
in
{
  programs.niri.settings.binds = workspaces // directions // {
    "Mod+T".action.spawn = [ "xdg-terminal-exec" ];
    "Mod+Space" = shell "Application Launcher" [ "spotlight" "toggle" ];
    "Alt+Space" = shell "Spotlight Bar" [ "spotlight-bar" "toggle" ];
    "Mod+V" = shell "Clipboard Manager" [ "clipboard" "toggle" ];
    "Mod+Comma" = shell "Settings" [ "settings" "focusOrToggle" ];
    "Mod+M" = shell "Task Manager" [ "processlist" "focusOrToggle" ];
    "Ctrl+Alt+Delete" = shell "Task Manager" [ "processlist" "focusOrToggle" ];
    "Mod+Alt+L" = shell "Lock Screen" [ "lock" "lock" ];
    "Mod+X" = shell "Power Menu: Toggle" [ "powermenu" "toggle" ];
    "Mod+N" = shell "Notification Center" [ "notifications" "toggle" ];
    "Mod+Shift+N" = shell "Notepad" [ "notepad" "toggle" ];
    "Mod+Y" = shell "Browse Wallpapers" [ "dash" "toggle" "wallpaper" ];
    "Mod+Shift+W" = shell "Create window rule" [ "window-rules" "toggle" ];
    "Ctrl+Shift+R" = shell "Rename Workspace" [ "workspace-rename" "open" ];
    "Mod+P" = {
      hotkey-overlay.title = "Cycle Display Profile";
      action.spawn = [ "dms" "ipc" "outputs" "cycleProfile" ];
    };

    XF86AudioRaiseVolume = media [ "audio" "increment" "3" ];
    XF86AudioLowerVolume = media [ "audio" "decrement" "3" ];
    XF86AudioMute = media [ "audio" "mute" ];
    XF86AudioMicMute = media [ "audio" "micmute" ];
    XF86AudioPlay = media [ "mpris" "playPause" ];
    XF86AudioPause = media [ "mpris" "playPause" ];
    XF86AudioPrev = media [ "mpris" "previous" ];
    XF86AudioNext = media [ "mpris" "next" ];
    "Ctrl+XF86AudioRaiseVolume" = media [ "mpris" "increment" "3" ];
    "Ctrl+XF86AudioLowerVolume" = media [ "mpris" "decrement" "3" ];
    XF86MonBrightnessUp = media [ "brightness" "increment" "5" "" ];
    XF86MonBrightnessDown = media [ "brightness" "decrement" "5" "" ];

    "Mod+Q" = once "close-window";
    "Mod+D" = once "toggle-overview";
    "Mod+Tab" = once "toggle-overview";
    "Mod+Shift+Slash" = bind "show-hotkey-overlay";
    "Mod+Escape" = (bind "toggle-keyboard-shortcuts-inhibit") // { allow-inhibiting = false; };
    "Mod+Shift+E" = bind "quit";
    "Mod+Shift+P" = bind "power-off-monitors";

    "Mod+Left" = bind "focus-column-left";
    "Mod+Right" = bind "focus-column-right";
    "Mod+H" = bind "focus-column-left";
    "Mod+L" = bind "focus-column-right";
    "Mod+J" = bind "focus-window-down";
    "Mod+K" = bind "focus-window-up";
    "Mod+Shift+Up" = bind "move-window-up";
    "Mod+Shift+Down" = bind "move-window-down";
    "Mod+Shift+Ctrl+Up" = bind "move-column-to-monitor-up";
    "Mod+Shift+Ctrl+Down" = bind "move-column-to-monitor-down";
    "Mod+Home" = bind "focus-column-first";
    "Mod+End" = bind "focus-column-last";
    "Mod+Ctrl+Home" = bind "move-column-to-first";
    "Mod+Ctrl+End" = bind "move-column-to-last";
    "Mod+WheelScrollLeft" = bind "focus-column-left";
    "Mod+WheelScrollRight" = bind "focus-column-right";
    "Mod+Shift+WheelScrollUp" = bind "focus-column-left";
    "Mod+Shift+WheelScrollDown" = bind "focus-column-right";
    "Mod+Ctrl+WheelScrollLeft" = bind "move-column-left";
    "Mod+Ctrl+WheelScrollRight" = bind "move-column-right";
    "Mod+Ctrl+Shift+WheelScrollUp" = bind "move-column-left";
    "Mod+Ctrl+Shift+WheelScrollDown" = bind "move-column-right";

    "Mod+Up" = bind "focus-workspace-up";
    "Mod+Down" = bind "focus-workspace-down";
    "Mod+Page_Up" = bind "focus-workspace-up";
    "Mod+Page_Down" = bind "focus-workspace-down";
    "Mod+Ctrl+Up" = bind "move-column-to-workspace-up";
    "Mod+Ctrl+Down" = bind "move-column-to-workspace-down";
    "Mod+Ctrl+I" = bind "move-column-to-workspace-up";
    "Mod+Ctrl+U" = bind "move-column-to-workspace-down";
    "Mod+Shift+Page_Up" = bind "move-workspace-up";
    "Mod+Shift+Page_Down" = bind "move-workspace-down";
    "Mod+Shift+I" = bind "move-workspace-up";
    "Mod+Shift+U" = bind "move-workspace-down";
    "Mod+WheelScrollUp" = wheel "focus-workspace-up";
    "Mod+WheelScrollDown" = wheel "focus-workspace-down";
    "Mod+Ctrl+WheelScrollUp" = wheel "move-column-to-workspace-up";
    "Mod+Ctrl+WheelScrollDown" = wheel "move-column-to-workspace-down";

    "Mod+BracketLeft" = bind "consume-or-expel-window-left";
    "Mod+BracketRight" = bind "consume-or-expel-window-right";
    "Mod+Period" = bind "expel-window-from-column";
    "Mod+C" = bind "center-column";
    "Mod+Ctrl+C" = bind "center-visible-columns";
    "Mod+F" = bind "maximize-column";
    "Mod+Shift+F" = bind "fullscreen-window";
    "Mod+Ctrl+F" = bind "expand-column-to-available-width";
    "Mod+R" = bind "switch-preset-column-width";
    "Mod+Shift+R" = bind "switch-preset-window-height";
    "Mod+Ctrl+R" = bind "reset-window-height";
    "Mod+Minus".action.set-column-width = "-10%";
    "Mod+Equal".action.set-column-width = "+10%";
    "Mod+Shift+Minus".action.set-window-height = "-10%";
    "Mod+Shift+Equal".action.set-window-height = "+10%";
    "Mod+W" = bind "toggle-column-tabbed-display";
    "Mod+Shift+T" = bind "toggle-window-floating";
    "Mod+Shift+V" = bind "switch-focus-between-floating-and-tiling";

    Print = bind "screenshot";
    XF86Launch1 = bind "screenshot";
    "Ctrl+Print" = bind "screenshot-screen";
    "Ctrl+XF86Launch1" = bind "screenshot-screen";
    "Alt+Print" = bind "screenshot-window";
    "Alt+XF86Launch1" = bind "screenshot-window";
  } // lib.optionalAttrs (config.home.file ? ".local/bin/region-record") {
    "Mod+Alt+G".action.spawn = [ "${config.home.homeDirectory}/.local/bin/region-record" ];
    "Mod+Shift+X".action.spawn-sh = ''
      region=$(slurp) || exit 0
      grim -g "$region" - | satty --filename - --copy-command wl-copy --early-exit copy \
        --output-filename "$HOME/Pictures/Screenshots/annotated-%Y%m%d_%H%M%S.png"
    '';
  };
}
