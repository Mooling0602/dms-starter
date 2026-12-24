# Input used only by apps/ely-office/default.nix.

{
  ely-office = {
    url = "github:ELY-Open-Source/ElyOffice";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
