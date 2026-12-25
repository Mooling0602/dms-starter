inputs:
let
  evaluated = inputs.nixpkgs.lib.evalModules {
    specialArgs = {
      inherit inputs;
      inherit (inputs) self;
    };
    modules = [
      inputs.flake-file.flakeModules.flake
      ./flake-file.nix
    ];
  };

  # The repository's hosts are x86_64-linux; scope maintenance tools the same way.
  system = "x86_64-linux";
  pkgs = inputs.nixpkgs.legacyPackages.${system};
in
evaluated.config.outputs inputs
// {
  # Expose only write-flake: flake-file's write-inputs command would overwrite
  # the canonical inputs.nix inventory in this repository.
  packages.${system}.write-flake =
    evaluated.config.flake-file.apps.write-flake pkgs;

  checks.${system}.check-flake-file =
    evaluated.config.flake-file.check-flake-file pkgs;
}
