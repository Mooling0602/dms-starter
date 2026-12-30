# Match the client and service published by the Nightly cache workflow.
# Other nix-packages consumers continue to follow the system Nixpkgs.
{
  nyanpasu-nixpkgs.url = "https://releases.nixos.org/nixos/unstable/nixos-27.05pre1152056.08188e722768/nixexprs.tar.zst";
  nyanpasu = {
    url = "github:Mooling0602/nix-packages/20a2ef5b653823870a400a7ab689af7978fc0d2d";
    inputs.nixpkgs.follows = "nyanpasu-nixpkgs";
  };
}
