# Global wiring shared by every host, injected by flake.nix alongside
# ./hosts/<hostname>: the nixpkgs overlay set and the Home Manager bridge.
# Device identity stays in hosts/<host>/default.nix; anything desktop
# specific belongs in modules/desktop/<name>/ instead.

{ config, inputs, hostname, ... }:

{
  nixpkgs.overlays = import ../overlays { inherit inputs; };

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";

  # my.username comes from ./hosts/<hostname>/default.nix.
  home-manager.users.${config.my.username} = {
    # Only desktop-independent modules belong here. DMS Home Manager
    # modules (dank-material-shell / dsearch / dank-calendar) are imported
    # by the active desktop layer, see modules/desktop/dms-with-niri;
    # importing them here would leave dms-shell, dsearch, dankcalendar and
    # fcitx5-dms-theme-sync active under KDE too.
    # Flake HM modules are referenced by this wiring module (which has
    # access to inputs via specialArgs) instead of inside ./home, so HM
    # modules never need an inputs argument; same pattern as the desktop
    # layer's system.nix.
    imports = [
      ./home
      inputs.nix4nvchad.homeManagerModules.default
      inputs.codex-desktop.homeManagerModules.default
    ];

    # api-key-model-visibility was retired upstream (desktop builds 26.1215+
    # natively show API-key provider models in the picker). Third-party
    # providers are configured via ~/.codex/config.toml + ~/.codex/models.json
    # (model_catalog_json); see DeepSeek's official Codex integration guide.
    programs.codexDesktopLinux = {
      enable = true;
      computerUseUi.enable = true;
    };

    # Override the package's X11 default for both terminal and app-menu launches.
    # Auto selects native Wayland when available and still supports X11 sessions.
    home.sessionVariables.CODEX_OZONE_PLATFORM = "auto";
    systemd.user.sessionVariables.CODEX_OZONE_PLATFORM = "auto";
  };

  home-manager.extraSpecialArgs = inputs // {
    inherit hostname;
    username = config.my.username;
    displayScale = config.my.displayScale;
    # Shared with the desktop layer's [location] table and with the login screen,
    # so both cross sunrise/sunset at the same moment.
    inherit (config.my) solarLocation;
  };
}
