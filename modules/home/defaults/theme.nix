{
  config,
  pkgs,
  x11DisplayScale,
  ...
}:

# Home-manager module for global desktop theme settings, has been imported by default.

{
  # Expose the cursor files in user icon directories visible to Steam Runtime.
  home.pointerCursor = {
    enable = true;
    package = pkgs.kdePackages.breeze;
    name = "breeze_cursors";
    size = 24;
  };

  # Xft.dpi is the session-wide font DPI X11 clients read, WPS among them. It
  # follows the selected X11 reference monitor binding when one is configured.
  # It only reaches the X server through the spawn-at-startup hook in the niri
  # config; nothing loads ~/.Xresources on its own under xwayland-satellite.
  xresources.properties = {
    "Xcursor.size" = config.home.pointerCursor.size;
    "Xft.dpi" = builtins.floor (96 * x11DisplayScale);
  };

  dconf.settings = {
    "org/gnome/desktop/interface" = {
      cursor-theme = config.home.pointerCursor.name;
      cursor-size = config.home.pointerCursor.size;
      # On Wayland, Chrome/GTK4 read this via xdg-desktop-portal
      # (Settings -> gtk).
      font-name = "Sarasa UI SC 11";
    };
  };

  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      sansSerif = [ "Sarasa UI SC" ];
      serif = [ "Sarasa UI SC" ];
      monospace = [ "Maple Mono NF CN" ];
    };

    # system-ui is the most common first family on modern websites, but
    # fontconfig does not know it and fuzzy-matches the bitmap "System"
    # (cvgasys.fon) under ~/.local/share/fonts/win-fonts, wrecking system-ui
    # fonts in Chrome. Alias it to the generic sans-serif family so the
    # defaultFonts Sarasa stack takes over. Priority 51 loads it before
    # 52-hm-default-fonts.conf.
    configFile.system-ui-alias = {
      enable = true;
      priority = 51;
      text = ''
        <?xml version="1.0"?>
        <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
        <fontconfig>
          <description>Map system-ui to the sans-serif stack</description>
          <alias binding="same">
            <family>system-ui</family>
            <prefer><family>sans-serif</family></prefer>
          </alias>
        </fontconfig>
      '';
    };
  };

  # Pretty beautiful wallpapers from the Internet (in assets/ resource folder)
  home.file.".local/share/wallpapers/wallpaper-light.png".source =
    ../../../assets/wallpaper-light-kokomi.png;
  home.file.".local/share/wallpapers/wallpaper-dark.png".source =
    ../../../assets/wallpaper-dark-cyrene.png;

  home.packages = with pkgs; [
    # Fonts
    sarasa-gothic
    noto-fonts-cjk-serif
    maple-mono.NF-CN

    # Icon theme
    tela-icon-theme

    # Qt theming and some kde utils; qt6ct is patched globally in overlays/qt6ct-kde.nix.
    qt6Packages.qt6ct
    libsForQt5.qt5ct
    kdePackages.plasma-integration
    kdePackages.qqc2-desktop-style
    kdePackages.kservice
  ];
}
