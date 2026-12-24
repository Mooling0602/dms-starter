# DeepSeek Harness input owned by the application layer.
# overlays/custom-packages.nix exposes dsh and dsh-desktop from it.

{
  deepseek-harness-linux = {
    url = "github:Mooling0602/deepseek-harness-linux";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
