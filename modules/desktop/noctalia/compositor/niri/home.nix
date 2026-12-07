{ ... }:

{
  imports = [ ./niri.nix ./packages.nix ./xdg-portals.nix ];
  programs.noctalia.settings = {
    backdrop = {
      enabled = true;
      blur_intensity = 0.5;
      tint_intensity = 0.3;
    };
    theme.templates.user.niri-colors = {
      input_path = "niri-palette.kdl";
      output_path = "$XDG_CONFIG_HOME/niri/noctalia.kdl";
    };
  };
  xdg.configFile."noctalia/niri-palette.kdl".source = ./niri-palette.kdl;
}
