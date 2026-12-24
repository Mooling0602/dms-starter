{ config, lib, pkgs, ... }:

# Basic system packages you should use.

{
  programs.dconf.enable = !config.my.noDisplay;

  nixpkgs.config = {
    allowUnfree = true;
  };

  # Exclude the GNOME file manager; KDE/Dolphin is used instead.
  environment.gnome.excludePackages = lib.optionals (!config.my.noDisplay) (with pkgs; [
    nautilus
  ]);

  environment.systemPackages = with pkgs; [
    bubblewrap
    git
    vim
    curl
    wget
    brightnessctl
    smartmontools
    pulseaudio
    nil
    nixd
    gnumake
    gcc
    python3
  ] ++ lib.optionals (!config.my.noDisplay) (with pkgs; [
    gsettings-desktop-schemas
    glib
    accountsservice
  ]);

  # Fix dolphin application menu
  environment.etc."xdg/menus/applications.menu".source = lib.mkIf (!config.my.noDisplay)
    "${pkgs.kdePackages.plasma-workspace}/etc/xdg/menus/plasma-applications.menu";


  # Keep both schema sets: overriding this with only gsettings-desktop-schemas
  # hides org.gtk.Settings.FileChooser from GTK applications.
  environment.sessionVariables.GSETTINGS_SCHEMA_DIR = lib.mkIf (!config.my.noDisplay) (lib.concatStringsSep ":" [
    "${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}/glib-2.0/schemas"
    "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}/glib-2.0/schemas"
  ]);
}
