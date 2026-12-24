{ codex-desktop, lib, noDisplay, ... }:

# OpenAI's agent harness.

{
  imports = [ codex-desktop.homeManagerModules.default ];

  config = lib.mkIf (!noDisplay) {
    # api-key-model-visibility was retired upstream (the desktop build
    # 26.1215+ natively shows API-key provider models in the picker).
    # Third-party providers are configured via ~/.codex/config.toml +
    # ~/.codex/models.json (model_catalog_json); see DeepSeek's official
    # Codex integration guide.
    programs.codexDesktopLinux = {
      enable = true;
      computerUseUi.enable = true;
    };

    home.sessionVariables.CODEX_OZONE_PLATFORM = "auto";
    systemd.user.sessionVariables.CODEX_OZONE_PLATFORM = "auto";
  };
}
