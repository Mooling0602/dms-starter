{
  description = "NixOS configuration for DankMaterialShell desktop";

  inputs = import ./inputs.nix;

  outputs =
    inputs@{
      nixpkgs,
      home-manager,
      ...
    }:
    let
      # Enumerate only directories under hosts/: the directory name is the
      # hostname, and device identity lives in each hosts/<host>/default.nix.
      # Adding a device means adding a directory, not editing this file.
      entries = builtins.readDir ./hosts;
      hostNames = builtins.filter (
        name: entries.${name} == "directory" && builtins.pathExists ./hosts/${name}/default.nix
      ) (builtins.attrNames entries);
    in
    {
      nixosConfigurations = nixpkgs.lib.genAttrs hostNames (hostname: nixpkgs.lib.nixosSystem {
        # Inject the directory name; hosts/<host>/default.nix uses it as
        # my.hostname. inputs is injected too, so system modules and
        # modules/core.nix can reach any input without extra wiring here.
        specialArgs = { inherit hostname inputs; };
        modules = [
          ./hosts/${hostname}
          home-manager.nixosModules.home-manager
          # Shared wiring (overlays + Home Manager bridge).
          ./modules/core.nix
        ];
      });
    };
}
