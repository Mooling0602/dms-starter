# DeepSeek Harness input owned by the application layer.
# overlays/custom-packages.nix exposes dsh and dsh-desktop from it.

{
  # Preserve the release's Nixpkgs pin to match the mooling Cachix builds.
  deepseek-harness-linux.url = "github:Mooling0602/deepseek-harness-linux";
}
