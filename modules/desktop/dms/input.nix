# Flake inputs owned by the DMS desktop layer.

{
  dms = {
    url = "github:AvengeMedia/DankMaterialShell";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  # Used by the DMS desktop layer.
  dgop = {
    url = "github:AvengeMedia/dgop";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  danksearch = {
    url = "github:AvengeMedia/danksearch";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  dankcalendar = {
    url = "github:AvengeMedia/dankcalendar";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
