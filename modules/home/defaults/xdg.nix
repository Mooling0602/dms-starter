{ ... }:

# Home-manager module for xdg protocols declaration, has been imported by default.
#
# NixOS does not run xdg-user-dirs-update for a session: the package ships the
# autostart entry that does it, but nothing installs or launches that here, so a
# fresh home ends up with no user-dirs.dirs and none of the standard
# directories. Declaring them instead keeps the names English regardless of the
# session locale, which is what xdg-user-dirs-update would otherwise localize.
#
# The module also writes user-dirs.conf with "enabled=False", so the updater
# leaves the read-only generated file alone instead of trying to rewrite it.

{
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };
}
