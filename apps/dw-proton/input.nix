# Input used by modules/optional/gaming.nix for Steam compatibility tools.

{
  dw-proton = {
    url = "github:imaviso/dwproton-flake";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
