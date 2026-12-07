{ ... }:

{
  imports = [ ./umbriel.nix ./xdg-portals.nix ];
  programs.noctalia.settings = {
    theme.templates.user.umbriel-colors = {
      input_path = "umbriel-palette.toml";
      output_path = "$XDG_CONFIG_HOME/umbriel/noctalia.toml";
    };
    shell.screenshot = {
      directory = "~/Pictures/Screenshots";
      filename_pattern = "Screenshot from %Y-%m-%d %H-%M-%S";
      append_mode_suffix = false;
    };
    shell.umbriel_overview_close_on_launch_enabled = true;
  };
  xdg.configFile."noctalia/umbriel-palette.toml".source = ./umbriel-palette.toml;
}
