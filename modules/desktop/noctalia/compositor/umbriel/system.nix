{ config, lib, pkgs, ... }:

let
  wlrootsCpuCopy = pkgs.wlroots_0_20.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ../../../../../patches/wlroots-0.20-mgpu-cpu-copy.patch
    ];
  });
  umbrielCpuCopy = pkgs.umbriel.override { wlroots_0_20 = wlrootsCpuCopy; };

  monitorNames = builtins.attrNames config.provide.my.displayBindings;

  renderOutput = name:
    let
      binding = config.provide.my.displayBindings.${name};
      scale = if binding.scale == null then config.my.displayScale else binding.scale;
      transform = if binding.transform == 0 then "normal" else toString binding.transform;
    in
    lib.concatStrings [
      "[output.${builtins.toJSON binding.output}]\n"
      "mode = ${builtins.toJSON binding.mode}\n"
      "scale = ${builtins.toJSON scale}\n"
      "transform = ${builtins.toJSON transform}\n"
      (lib.optionalString binding.vrr "vrr = \"fullscreen\"\n")
    ];

  umbrielOutputFile = pkgs.writeText "umbriel-outputs.toml"
    (lib.concatStringsSep "\n" (map renderOutput monitorNames));

  umbrielConfigFile = pkgs.runCommand "umbriel-config.toml" {
    nativeBuildInputs = [ umbrielCpuCopy ];
  } ''
    mkdir check
    cp ${./umbriel-config.toml} check/config.toml
    cp ${./umbriel-host-default.toml} check/host.toml
    cp ${umbrielOutputFile} check/outputs.toml
    umbriel config validate -c "$(pwd)/check/config.toml"
    cp ${./umbriel-config.toml} $out
  '';
in
{
  config = lib.mkIf (config.my.compositor == "umbriel") {
    provide.my.compositorDisplayProtocol = "wayland";
    programs.umbriel.enable = true;
    programs.umbriel.package = umbrielCpuCopy;
    home-manager.extraSpecialArgs.umbrielConfigFile = umbrielConfigFile;
    home-manager.extraSpecialArgs.umbrielOutputFile = umbrielOutputFile;
    home-manager.sharedModules = [ ./home.nix ];
  };
}
