# Zen Browser input owned by the application layer.
# overlays/custom-packages.nix exposes zen-browser from it.

{
  zen-browser = {
    url = "github:youwen5/zen-browser-flake";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
