{
  config,
  dms,
  dmsNiriPackage,
  niri,
  pkgs,
  ...
}:

# Home Manager module for the DMS Niri compositor.
#
# DMS 2.3's Niri integration is an add-on to niri-flake's Home Manager config
# module: it contributes the top-level niri/config.kdl includes that pull in
# hm.kdl and the fragments DMS writes at runtime. Import the config-only module
# instead of homeModules.niri, because this desktop's NixOS layer already owns
# the portal and keyring setup.
{
  imports = [
    ../../xdg-portals.nix
    niri.homeModules.config
    dms.homeModules.niri
  ];

  programs.niri = {
    # Match the session compositor installed by the NixOS module. niri-flake's
    # own default is Niri 25.08, which cannot evaluate against this nixpkgs.
    package = dmsNiriPackage;
    # hm.kdl keeps only the session hooks that DMS does not generate. Layout
    # and appearance stay in DMS's writable dms/*.kdl fragments, which the
    # generated config includes after hm.kdl.
    settings = {
      # niri-flake renders `border { off; }` when this stays false, which would
      # keep DMS's later border width without turning the border on. Enabling
      # it also triggers the border fix that DMS appends after every include.
      layout.border.enable = true;

      # Keep the shared pointer cursor until DMS's runtime cursor fragment
      # overrides it from the settings GUI.
      cursor = {
        theme = config.home.pointerCursor.name;
        size = config.home.pointerCursor.size;
      };

      # Load the X resources that modules/home/defaults/theme.nix writes. The X
      # server starts on demand, so retry until xwayland-satellite accepts the
      # merge; otherwise Xft.dpi is never set for XWayland applications.
      spawn-at-startup = [
        {
          sh = "until ${pkgs.xrdb}/bin/xrdb -merge \"$HOME/.Xresources\" 2>/dev/null; do sleep 1; done";
        }
      ];

      # Emergency release of an InputCapture grab. Niri handles its own binds
      # before the client, so this is the only reliable way out while the
      # pointer is locked and the keyboard is exclusive.
      binds."Mod+Shift+Space" = {
        allow-inhibiting = false;
        action.spawn = [ "${pkgs.niri-input-portal}/bin/niri-input-portal" "--release" ];
      };
    };
  };

  programs.dank-material-shell.niri = {
    # DMS runs as a systemd user service, so start-at-login must not also spawn
    # a second DMS instance from Niri.
    enableSpawn = false;
    includes = {
      enable = true;
      # DMS 2.3 writes dms/input.kdl but omits "input" from its default
      # filesToInclude list. Listing the full set here makes keyboard and
      # pointer settings from DMS take effect.
      filesToInclude = [
        "alttab"
        "animations"
        "binds"
        "colors"
        "cursor"
        "input"
        "layout"
        "outputs"
        "windowrules"
        "wpblur"
      ];
    };
  };
}
