{ config, inputs, lib, pkgs, ... }:

let
  upstream = inputs.umbriel.packages.${pkgs.stdenv.hostPlatform.system};
  useUpstream = config.programs.umbriel.package.outPath == upstream.default.outPath;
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
    nativeBuildInputs = [ config.programs.umbriel.package ];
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
  config = lib.mkIf (builtins.elem "umbriel" config.my.compositors) {
    provide.my.compositorDisplayProtocol = "wayland";
    programs.umbriel = {
      enable = true;
      package = lib.mkDefault upstream.default;
      portalPackage = lib.mkIf useUpstream (lib.mkDefault upstream.xdg-desktop-portal-umbriel);
    };
    nix.settings = lib.mkIf useUpstream {
      extra-substituters = [ "https://noctalia.cachix.org" ];
      extra-trusted-public-keys = [ "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=" ];
    };
    home-manager.extraSpecialArgs.umbrielConfigFile = umbrielConfigFile;
    home-manager.extraSpecialArgs.umbrielOutputFile = umbrielOutputFile;
    home-manager.sharedModules = [ ./home.nix ];
  };
}
