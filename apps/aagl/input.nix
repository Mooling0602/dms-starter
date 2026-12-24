# Anime game launcher ecosystem input owned by the application layer.
# overlays/default.nix includes its overlay, which provides sleepy-launcher
# and other anime game packages.

{
  aagl = {
    url = "github:ezKEa/aagl-gtk-on-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
