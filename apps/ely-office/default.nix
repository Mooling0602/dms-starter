{ ely-office, pkgs, ... }:

# Upstream Ely Office suite, packaged from its official AppImages.

let
  # Re-evaluate the upstream flake with its AppImage runtime dependency added.
  # See MAINTENANCE.md for the failure and removal conditions.
  elyNixpkgs = ely-office.inputs.nixpkgs;
  system = pkgs.stdenv.hostPlatform.system;
  elyPkgs = elyNixpkgs.legacyPackages.${system};
  fixedElyPkgs = elyPkgs // {
    appimageTools = elyPkgs.appimageTools // {
      wrapType2 = args: elyPkgs.appimageTools.wrapType2 (args // {
        extraPkgs = runtimePkgs: (args.extraPkgs runtimePkgs) ++ [ runtimePkgs.libgpg-error ];
      });
    };
  };
  fixedElyNixpkgs = elyNixpkgs // {
    legacyPackages = elyNixpkgs.legacyPackages // { ${system} = fixedElyPkgs; };
  };
  elyOffice = (import "${ely-office}/flake.nix").outputs {
    self = ely-office;
    nixpkgs = fixedElyNixpkgs;
  };
in
{
  home.packages = [
    elyOffice.packages.${system}.default
  ];
}
