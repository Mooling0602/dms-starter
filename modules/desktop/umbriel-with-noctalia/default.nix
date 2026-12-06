{ ... }:

# Home-manager module, can be imported in user space.
# Home-manager layer of the desktop module umbriel-with-noctalia.
#
# The shell settings are the same set noctalia-with-niri declares, because they
# describe Noctalia, not the compositor. Two niri-only pieces are left out:
# [backdrop], which renders a layer-shell wallpaper for niri's overview (Umbriel
# has its own overview and blur), and the built-in niri template, which writes
# into the config directory owned by dms-with-niri.
#
# The built-in umbriel template is also left out on purpose. Its apply.sh edits
# ~/.config/umbriel/config.toml in place to add the palette include, and that
# file is a read-only store symlink here; instead "umbriel-colors" renders the
# same palette payload without a hook, and umbriel-config.toml declares the
# optional include itself.

let
  optionalImports = import ../../../utils/optional_import.nix;
in
{
  imports = optionalImports [
    ./umbriel.nix
    ./xdg-portals.nix
    ../noctalia-with-niri/terminal.nix
    ../noctalia-with-niri/ui.nix
    ../noctalia-with-niri/fcitx-theme-sync.nix
    ../noctalia-with-niri/theme-auto.nix
  ];

  # Noctalia reads every ~/.config/noctalia/*.toml first and settings.toml last,
  # and the settings menu writes to settings.toml. Declaring config.toml here
  # therefore seeds the desktop look without ever blocking the UI.
  #
  # systemd.enable supervises the shell in the session: the unit follows
  # config.wayland.systemd.target, which is graphical-session.target under
  # Umbriel (the packaged umbriel.service is Type=notify and queues that target
  # once sockets and the session environment are ready), and restarts on
  # failure. No autostart entry is needed for the shell.
  programs.noctalia = {
    enable = true;
    systemd.enable = true;

    settings = {
      shell.avatar_path = "~/.face";

      # Noctalia registers its polkit authentication agent only when this key is
      # set; upstream default is false, and nothing else answers privileged
      # prompts on this host.
      shell.polkit_agent = true;

      wallpaper = {
        enabled = true;
        directory = "~/.local/share/wallpapers";
        default.path = "~/.local/share/wallpapers/wallpaper-dark.png";
      };

      theme = {
        mode = "auto";
        source = "wallpaper";
        wallpaper_scheme = "m3-content";

        templates = {
          enable_builtin_templates = true;
          builtin_ids = [
            "alacritty"
            "btop"
            "ghostty"
            "gtk3"
            "gtk4"
            "kcolorscheme"
            "qt"
            "starship"
          ];

          community_ids = [
            "claude-code"
            "codex"
            "opencode"
            "pi-agent"
            "zen-browser"
            "discord"
            "telegram"
            "libreoffice"
            "vscode"
            "zed"
            "heroiclauncher"
            "prismlauncher"
            "steam"
            "fastfetch"
            "obs"
            "zellij"
            "herdr"
            "konsole"
            "lazygit"
            "tmux"
            "yazi"
          ];

          # Umbriel's official template keeps its payload but drops apply.sh: the
          # hook rewrites ~/.config/umbriel/config.toml, which is a read-only
          # store symlink managed by Home Manager. The output is the optional
          # include that umbriel-config.toml already names, so only the palette
          # file has to be produced.
          user.umbriel-colors = {
            input_path = "umbriel-palette.toml";
            output_path = "$XDG_CONFIG_HOME/umbriel/noctalia.toml";
          };

          user.kitty-colors = {
            input_path = "kitty-palette.conf";
            output_path = "$XDG_CONFIG_HOME/kitty/themes/noctalia.conf";
          };

          user.nvim-palette = {
            input_path = "nvim-palette.lua";
            output_path = "$XDG_STATE_HOME/nvim/desktop-palette.lua";
            post_hook = "pkill -SIGUSR1 nvim >/dev/null 2>&1 || true";
          };
        };
      };

      # Screenshot output policy shared by every Noctalia capture command. The
      # directory and pattern match the niri binding this desktop replaces; the
      # per-mode suffix is off so a capture keeps exactly the pattern.
      shell.screenshot = {
        directory = "~/Pictures/Screenshots";
        filename_pattern = "Screenshot from %Y-%m-%d %H-%M-%S";
        append_mode_suffix = false;
      };

      # Copy wallpaper, palette, theme mode, corner radius scale, shell font and
      # monitor layout to the login screen whenever one of them changes. The
      # greeter keeps the last synced copy in /var/lib, so a logout or reboot
      # still shows the current appearance.
      shell.greeter_sync.auto_sync = true;

      widget.tray.hide_passive = false;
      widget.privacy.hide_inactive = true;

      bar.default = {
        # A square bar flush with the screen edges. The tint stays translucent
        # so the wallpaper shows through instead of a solid slab.
        background_opacity = 0.72;
        margin_ends = 0;
        radius = 0;
        # Carve the corners on the inner (bottom) edge concave so the bar ends
        # nest into the rounded top corners of a window below. The radii follow
        # the compositor window corner radius (20) and cap at half the bar
        # thickness (34 / 2 = 17).
        concave_edge_corners = true;
        radius_bottom_left = 20;
        radius_bottom_right = 20;
        contact_shadow = true;

        center = [
          "clock"
          "media"
          "privacy"
        ];

        end = [
          "tray"
          "notifications"
          "clipboard"
          "network"
          "bluetooth"
          "volume"
          "brightness"
          "battery"
          "control-center"
          "session"
        ];
      };

      dock = {
        enabled = true;
        auto_hide = true;
        active_monitor_only = true;
        reserve_space = false;
        show_dots = true;
      };

      hot_corners.enabled = true;

      lockscreen.blurred_desktop = true;

      shell = {
        font_family = "Sarasa UI SC";
        time_format = "{:%H:%M:%S}";
        panel.transparency_mode = "glass";
        telemetry_enabled = true;
      };

      widget = {
        battery.hide_when_plugged = true;
        clock.format = "{:%H:%M:%S}";
        media.hide_when_no_media = true;
        network = {
          show_label = false;
          show_vpn_label = true;
          vpn_status = "both";
        };
      };
    };
  };

  # Read-only: only the template engine reads these files. The kitty and nvim
  # payloads are shared with noctalia-with-niri, which owns their sources.
  xdg.configFile."noctalia/umbriel-palette.toml".source = ./umbriel-palette.toml;
  xdg.configFile."noctalia/kitty-palette.conf".source = ../noctalia-with-niri/kitty-palette.conf;
  xdg.configFile."noctalia/nvim-palette.lua".source = ../noctalia-with-niri/nvim-palette.lua;
}
