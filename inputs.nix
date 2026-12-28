# Flake input declaration inventory, evaluated by flake-file.nix to generate
# the literal root flake.nix and compared with its inputs by the architecture
# evaluation test. Inputs owned by an application or desktop layer live in
# input.nix fragments and are merged explicitly below. Shared infrastructure,
# general package sources, and inputs used across layers remain here.

let
  sharedInputs = {
    # Generates the literal root flake.nix from module options.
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
    ./apps/codex-desktop/input.nix
    ./apps/deepseek-harness/input.nix
    ./apps/dw-proton/input.nix
    ./apps/ely-office/input.nix
    ./apps/llm-agents/input.nix
    ./apps/nvchad/input.nix
    ./apps/qq/input.nix
    ./apps/zen-browser/input.nix
    ./modules/desktop/dms/input.nix
    ./modules/desktop/noctalia/input.nix
  ];
in
builtins.foldl' (acc: path: acc // (import path)) sharedInputs inputFragmentPaths
