# Inputs used only by apps/nvchad/default.nix.

{
  nvcfg = {
    url = "github:Mooling0602/NvCfg";
    flake = false;
  };
  nix4nvchad = {
    url = "github:nix-community/nix4nvchad";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.nvchad-starter.follows = "nvcfg";
  };
}
