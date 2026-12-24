{ pkgs, ... }:

# Ensure X11 apps can run.

{
  home.packages = with pkgs; [ xwayland-satellite ];
}
