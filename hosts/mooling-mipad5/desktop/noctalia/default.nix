{ config, lib, ... }:

{
  # The tablet's internal panel is portrait-native. At spaces where the panel
  # itself cannot rotate, noctalia-greeter runs its own wlroots compositor and
  # needs the same rotation as the Umbriel session.
  services.displayManager.noctalia-greeter = lib.mkIf (config.my.loginManager == "noctalia-greeter") {
    settings = {
      user.default = config.my.username;
      idle.timeout = 0;
      output.name = "DSI-1";
      output.transforms = "DSI-1:270";
    };
  };

  # Noctalia configuration shared with the laptop look: same location and
  # themes. nabu's backlight is a separate ktz8866 I2C chip, not the DRM
  # connector parent, so pin it to DSI-1 explicitly; automatic matching would
  # report brightness unavailable.
  home-manager.sharedModules = [
    ({ ... }: {
      programs.noctalia.settings.location.address = "赣州";
      xdg.configFile."noctalia/90-nabu-brightness.toml".text = ''
        [brightness.monitor.DSI-1]
        backend = "backlight"
        backlight_device = "ktz8866-backlight"
      '';
    })
  ];
}
