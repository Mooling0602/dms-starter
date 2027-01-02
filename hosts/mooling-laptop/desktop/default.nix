import ../../../modules/desktop/selection.nix {
  my.desktop = "noctalia";
  my.enabledDesktopLists = [ "noctalia" "dms" ];
  # Set my.multipleDesktops = false to keep just the base desktop on both GPUs.
  variants = import ./variants.nix;
}
