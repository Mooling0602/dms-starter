{ config, lib, pkgs, ... }:

# Home-manager module, has been imported in noctalia-with-niri.
#
# Terminal theming for the Noctalia/niri desktop session only.
#
# Noctalia's built-in templates render the current palette into a per-terminal
# theme file and then try to add the include to the terminal's own config:
#   ~/.config/alacritty/themes/noctalia.toml  ([general] import)
#   ~/.config/kitty/themes/noctalia.conf      (include themes/noctalia.conf)
#   ~/.config/ghostty/themes/noctalia         (theme = noctalia)
# Alacritty and ghostty skip that step when the include is already there, and
# print a warning when another config would be hidden, so their built-in
# templates only have to write the theme file. Kitty's apply.sh is different: it
# runs `touch` on ~/.config/kitty/kitty.conf before checking anything, which
# aborts under `set -e` once Home Manager has installed that file as a read-only
# store symlink. Kitty's theme file is therefore rendered by the layer's own
# user template in default.nix, and its built-in template is left disabled.
#
# Upstream documents that the application config has to stay writable, so the
# three settings below declare the include from the declarative side instead.
#
# Every file referenced here is generated at runtime by the shell (template IDs
# alacritty, kitty and ghostty), so the paths cannot be resolved or checked by
# Nix. All three terminals tolerate a missing theme file at run time, but
# ghostty is the exception during activation: home-manager's onFilesChange hook
# runs `ghostty +validate-config` whenever .config/ghostty/config changes, and
# that command exits nonzero while the theme file is absent. The activation
# script runs under `set -e`, so the whole activation stops there and every
# later entry is skipped, including reloadSystemd and the seedNiriCustomConfig
# step in niri.nix. The theme is therefore seeded below, once and only while
# absent, and ordered before onFilesChange; the shell overwrites the
# placeholder with the rendered palette when the session starts.
#
# The terminals themselves, their fonts and every desktop-independent
# preference live in modules/home/defaults/terminal.nix. Home Manager merges
# both sides, so the settings below are added to those rather than replacing
# them.

let
  # The contents do not matter until the shell replaces them, but the file has
  # to exist and parse: a theme file is ghostty config syntax, where only "#"
  # starts a comment ("//" is rejected as an unknown field). install is used
  # instead of cp so the seeded file is writable: a file in the nix store is
  # read-only, and the shell has to overwrite the placeholder with the
  # rendered palette.
  noctaliaThemePlaceholder = pkgs.writeText "ghostty-noctalia-theme" ''
    # Placeholder written by Home Manager. Noctalia replaces this file with
    # the rendered palette when the shell starts.
  '';
in
{
  programs.alacritty.settings.general.import = [ "~/.config/alacritty/themes/noctalia.toml" ];

  programs.kitty.extraConfig = ''
    include themes/noctalia.conf
  '';

  programs.ghostty.settings.theme = "noctalia";

  # entryBefore rather than entryAfter writeBoundary: the ghostty validation
  # hook lives inside the standard onFilesChange entry, and two entries that
  # both only declare entryAfter writeBoundary have no guaranteed order
  # between them, so the placeholder might arrive too late.
  home.activation.seedGhosttyNoctaliaTheme = lib.hm.dag.entryBefore [ "onFilesChange" ] ''
    theme_file=${lib.escapeShellArg "${config.xdg.configHome}/ghostty/themes/noctalia"}

    if [ ! -e "$theme_file" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/install -D -m 0644 \
        ${noctaliaThemePlaceholder} \
        "$theme_file"
    else
      # Same repair as the custom.kdl seed: a placeholder written before
      # install was used carries the read-only mode of the store file, and the
      # shell has to overwrite this path with the rendered palette.
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod u+w "$theme_file"
    fi
  '';
}
