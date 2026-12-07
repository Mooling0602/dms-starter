{ config, lib, pkgs, ... }:

let
  wlrootsCpuCopy = pkgs.wlroots_0_20.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ../../../../../patches/wlroots-0.20-mgpu-cpu-copy.patch
    ];
  });
  umbrielCpuCopy = pkgs.umbriel.override { wlroots_0_20 = wlrootsCpuCopy; };
  umbrielConfigFile = pkgs.runCommand "umbriel-config.toml" {
    nativeBuildInputs = [ umbrielCpuCopy ];
  } ''
    mkdir check
    cp ${./umbriel-config.toml} check/config.toml
    cp ${./umbriel-host-default.toml} check/host.toml
    umbriel config validate -c "$(pwd)/check/config.toml"
    cp ${./umbriel-config.toml} $out
  '';
in
{
  config = lib.mkIf (config.my.noctalia.compositor == "umbriel") {
    programs.umbriel.enable = true;
    programs.umbriel.package = umbrielCpuCopy;
    home-manager.extraSpecialArgs.umbrielConfigFile = umbrielConfigFile;
    home-manager.sharedModules = [ ./home.nix ];
  };
}
