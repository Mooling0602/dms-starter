{ config, lib, ... }:

# Should we necessarily need SystemD? That's a question.

{
  services.flatpak.enable = !config.my.noDisplay;
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;
  services.thermald.enable = true;
  services.accounts-daemon.enable = !config.my.noDisplay;

  # Dolphin/Solid uses UDisks2 to discover, mount, and safely eject removable
  # storage devices such as USB drives.
  services.udisks2.enable = true;

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  # Actually I don't use printer, but enable it anyway, maybe you need.
  services.printing.enable = true;

  services.openssh.enable = true;

  # services.envfs = {
  #   enable = true;
  #   extraFallbackPathCommands = ''
  #     ln -s ${pkgs.coreutils}/bin/true $out/true
  #   '';
  # }; # Disabled due to bugs before. idk if it should be used, but system can work without it.

  security.rtkit.enable = !config.my.noDisplay;
  services.pulseaudio.enable = lib.mkIf (!config.my.noDisplay) false;
  services.pipewire = lib.mkIf (!config.my.noDisplay) {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

}
