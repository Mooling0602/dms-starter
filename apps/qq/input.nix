# Input for the QQ Wayland launcher exposed by overlays/custom-packages.nix
# and installed by apps/qq/default.nix.

{
  # QQ Wayland fixes: screen sharing, screenshots and clipboard.
  linuxqq-wayland-fix = {
    url = "github:SHORiN-KiWATA/linuxqq-wayland-fix";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
