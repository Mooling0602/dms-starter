# Each entry resolves the same shared declarations against its own lock.
# Platform inventories add paths to owner-local fragments, not copies of inputs.
system:

let
  sharedInputs = {
    # Generates the literal flake.nix from module options.
    flake-file.url = "github:denful/flake-file/v0.8.0";
    # Use zstd tarball, see more in NixOS/nixpkgs#535272
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    }; # Shared compositor package for some desktop layers
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    }; # Home-Manager
    nix-packages = {
      url = "github:Mooling0602/nix-packages";
      inputs.nixpkgs.follows = "nixpkgs";
    }; # Package source, provide various apps.
  };

  # Application and desktop layer input fragments.
  inputFragmentPaths = [
    ./apps/aagl/input.nix
    ./apps/axolotl-launcher/input.nix
    ./apps/deepseek-harness/input.nix
    ./apps/dw-proton/input.nix
    ./apps/ely-office/input.nix
    ./apps/llm-agents/input.nix
    ./apps/nvchad/input.nix
    ./apps/qq/input.nix
    ./apps/zen-browser/input.nix
    ./modules/desktop/dms/input.nix
    ./modules/desktop/noctalia/input.nix
  ] ++ import ./platforms/${system}/inputs.nix;
  merge = acc: path:
    let
      fragment = import path;
      duplicates = builtins.attrNames (builtins.intersectAttrs acc fragment);
    in
    if duplicates == [ ] then acc // fragment
    else throw "Duplicate ${system} inputs in ${toString path}: ${builtins.concatStringsSep ", " duplicates}";
in
builtins.foldl' merge sharedInputs inputFragmentPaths
