{ fileManager, lib, noDisplay, ... }:

# Home-manager module for XDG user directories and MIME associations. It has
# been imported by default.
#
# NixOS does not run xdg-user-dirs-update for a session: the package ships the
# autostart entry that does it, but nothing installs or launches that here, so a
# fresh home ends up with no user-dirs.dirs and none of the standard
# directories. Declaring them instead keeps the names English regardless of the
# session locale, which is what xdg-user-dirs-update would otherwise localize.
#
# The module also writes user-dirs.conf with "enabled=False", so the updater
# leaves the read-only generated file alone instead of trying to rewrite it.
#
# Graphical users share MIME defaults for Dolphin, Kate, and the HTML browser
# exception. These associations do not install handlers: their package modules
# own installation, and a missing handler falls through to the remaining
# defaults. Headless users keep MIME management disabled.

let
  kate = [ "org.kde.kate.desktop" ];
  chrome = [ "com.google.Chrome.desktop" ];

  # shared-mime-info classifies most text and source formats under text/*.
  # These application types also contain editable text and have no canonical
  # text/* type. Legacy aliases remain in the list because some desktop files
  # still emit them and xdg-mime does not consistently canonicalize them.
  extraTextTypes = [
    "application/ecmascript"
    "application/javascript"
    "application/json"
    "application/json5"
    "application/sql"
    "application/toml"
    "application/typescript"
    "application/vnd.coffeescript"
    "application/vnd.dart"
    "application/x-javascript"
    "application/x-bat"
    "application/x-desktop"
    "application/x-fishscript"
    "application/x-gdscript"
    "application/x-ipynb+json"
    "application/x-perl"
    "application/x-php"
    "application/x-powershell"
    "application/x-ruby"
    "application/x-shellscript"
    "application/x-wine-extension-ps1"
    "application/x-yaml"
    "application/x-zerosize"
    "application/xhtml+xml"
    "application/xml"
    "application/yaml"
    "text/ecmascript"
    "text/x-c"
    "text/x-c++"
    "text/x-clojure"
    "text/x-dart"
    "text/x-diff"
    "text/x-fish"
    "text/x-java-source"
    "text/x-lisp"
    "text/x-markdown"
    "text/x-objcppsrc"
    "text/x-perl"
    "text/x-php"
    "text/x-ruby"
    "text/x-rust"
    "text/x-script.python"
    "text/x-sh"
    "text/x-sql"
    "text/x-swift"
    "text/x-typescript"
    "text/x-yaml"
    "text/xml"
    "text/yaml"
  ];
in
{
  config = lib.mkMerge [
    {
      xdg.userDirs = {
        enable = true;
        createDirectories = true;
      };
    }

    (lib.mkIf (!noDisplay) {
      xdg.mimeApps = {
        enable = true;

        # Send text and source formats to Kate. The exact application types
        # below cover plain-text data and source formats that do not live
        # under text/*. HTML overrides text/* so local web pages still open
        # in the browser.
        defaultApplications =
          {
            "text/*" = kate;
            "text/html" = chrome;
          }
          // lib.genAttrs extraTextTypes (_: kate)
          // lib.optionalAttrs (!fileManager.useCustom) {
            "inode/directory" = [ "org.kde.dolphin.desktop" ];
          };
      };
    })
  ];
}
