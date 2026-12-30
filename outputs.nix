target: inputs:
let
  inherit (inputs.nixpkgs) lib legacyPackages;
  forMaintainers = lib.genAttrs (builtins.attrNames (import ./platforms));
  evaluated = inputs.nixpkgs.lib.evalModules {
    specialArgs = {
      inherit inputs;
      inherit (inputs) self;
    };
    modules = [
      inputs.flake-file.flakeModules.flake
      (import ./flake-file.nix target)
    ];
  };

  generator = evaluated.config.flake-file;
in
evaluated.config.outputs inputs
// {
  # The machine running the generator need not match the target platform.
  # Do not expose write-inputs, which would replace the shared inventory.
  packages = forMaintainers (system:
    let pkgs = legacyPackages.${system}; in {
      write-flake = pkgs.writeShellScriptBin "write-flake" ''
        set -eu
        if [ ! -f flake-file.nix ] || [ ! -f platforms/default.nix ]; then
          echo 'Run write-flake from the configuration repository root.' >&2
          exit 1
        fi
        exec ${lib.getExe (generator.apps.write-flake pkgs)} "$@"
      '';
    });
  checks = forMaintainers (system: {
    check-flake-file = generator.check-flake-file legacyPackages.${system};
  });
}
