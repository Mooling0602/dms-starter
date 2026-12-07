{ ... }:

{
  programs.noctalia.settings.lockscreen_widgets = {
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
}
