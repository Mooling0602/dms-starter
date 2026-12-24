# Input used only by apps/codex-desktop/default.nix.

{
  # ChatGPT Community (codex-desktop): community repack of the official
  # Linux .deb, integrated through homeManagerModules.
  codex-desktop = {
    url = "github:ilysenko/codex-desktop-linux";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
