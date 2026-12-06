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
            "fcitx5"
            "fzf"
            "starship"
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

      # Settings picked in the GUI. Everything except credentials and the
      # wallpaper path is declared here, plugin ids and pinned applications
      # included; the plugins themselves and the community template downloads
      # still have to happen once in the settings window. theme-auto.nix owns
      # the wallpaper, so only that table stays in settings.toml.
      calendar = {
        enabled = true;
        refresh_minutes = 60;
        dedupe_events = true;
        account.personal_google.type = "google";
      };
      bluetooth = {
        connect_when_enabled = true;
        connection_notifications = true;
      };
      # The GUI slider stores the 0..1 fraction with a 0.01 step, so 0.01 is a
      # 1 percent brightness floor.
      brightness.minimum_brightness = 0.01;
      control_center.calendar.show_events_location = true;

      plugin_settings."icefish/phone-connect".language = "zh-Hans";
      plugins.enabled = [
        "tylorismusic/gamepad-display"
        "icefish/phone-connect"
      ];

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
          "bar_2"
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
        icon_shadow = true;
      };

      hot_corners = {
        enabled = true;
        top_left.action = "window_switcher";
      };

      lockscreen = {
        blurred_desktop = true;
        allow_empty_password = true;
      };

      # Lockscreen layout including the placement geometry. Bound to the
      # laptop's eDP-1 at 2560x1440 / scale 1.5 (1706x960 logical); move this
      # table into a host directory when another host adopts this layer.
      lockscreen_widgets = {
        enabled = true;
        widget_order = [
          "lockscreen-login-box@eDP-1"
          "lockscreen-widget-0000000000000001"
          "lockscreen-widget-0000000000000002"
          "lockscreen-widget-0000000000000003"
          "lockscreen-widget-0000000000000004"
        ];

        widget = {
          "lockscreen-login-box@eDP-1" = {
            box_height = 196.0;
            box_width = 810.0;
            cx = 853.5;
            cy = 830.0;
            output = "eDP-1";
            placement_height = 960.0;
            placement_width = 1706.0;
            rotation = 0.0;
            type = "login_box";

            settings = {
              background_color = "surface_container";
              background_opacity = 0.88;
              background_radius = 12.0;
              center_password_text = false;
              input_opacity = 1.0;
              input_radius = 6.0;
              layout = "regular";
              show_caps_lock = true;
              show_keyboard_layout = true;
              show_login_button = true;
              show_media = true;
              show_media_controls = true;
              show_password_reveal = true;
              show_session_buttons = true;
              show_unlock_hint = true;
              show_weather = true;
            };
          };

          lockscreen-widget-0000000000000001 = {
            box_height = 384.0;
            box_width = 512.0;
            cx = 1429.5;
            cy = 224.0;
            output = "eDP-1";
            placement_height = 960.0;
            placement_width = 1706.0;
            rotation = 0.0;
            type = "calendar";
          };

          lockscreen-widget-0000000000000002 = {
            box_height = 192.0;
            box_width = 320.0;
            cx = 181.5;
            cy = 576.0;
            output = "eDP-1";
            placement_height = 960.0;
            placement_width = 1706.0;
            rotation = 0.0;
            type = "media_player";

            settings = {
              album_art_background = true;
              audio_visualizer = true;
              hide_when_no_media = true;
              layout = "horizontal";
            };
          };

          lockscreen-widget-0000000000000003 = {
            box_height = 256.0;
            box_width = 320.0;
            cx = 181.5;
            cy = 160.0;
            output = "eDP-1";
            placement_height = 960.0;
            placement_width = 1706.0;
            rotation = 0.0;
            type = "weather";

            settings = {
              color = "primary";
              font_family = "";
              forecast_days = 3;
              shadow = false;
              show_forecast = true;
            };
          };

          lockscreen-widget-0000000000000004 = {
            box_height = 192.0;
            box_width = 448.0;
            cx = 837.5;
            cy = 576.0;
            output = "eDP-1";
            placement_height = 960.0;
            placement_width = 1706.0;
            rotation = 0.0;
            type = "clock";

            settings = {
              background = false;
              color = "primary";
              font_family = "Maple Mono NF CN";
              format = "{:%H:%M:%S}";
            };
          };
        };
      };

      shell = {
        font_family = "Sarasa UI SC";
        time_format = "{:%H:%M:%S}";
        panel.transparency_mode = "glass";
        telemetry_enabled = true;

        settings_window_translucent = true;
        screen_corners.enabled = true;
        launcher = {
          show_app_actions = true;
          pinned = [
            "dev.zed.Zed"
            "google-chrome"
            "deepseek-ai-dsh-desktop"
          ];
        };
        launch_apps_as_systemd_services = true;

        # Umbriel only: close the overview when a window is launched.
        umbriel_overview_close_on_launch_enabled = true;
      };

      widget = {
        bar_2.type = "icefish/phone-connect:bar";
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
