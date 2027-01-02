{ config, lib, pkgs, ... }:

let
  monitorNames = builtins.attrNames config.provide.my.displayBindings;

  renderOutput = name:
    let
      binding = config.provide.my.displayBindings.${name};
      scale = if binding.scale == null then config.my.displayScale else binding.scale;
      transform = if binding.transform == 0 then "normal" else toString binding.transform;
    in
    lib.concatStrings [
      "output ${builtins.toJSON binding.output} {\n"
      "    mode ${builtins.toJSON binding.mode}\n"
      "    scale ${builtins.toJSON scale}\n"
      "    transform ${builtins.toJSON transform}\n"
      (lib.optionalString binding.vrr "    variable-refresh-rate on-demand=true\n")
      "}\n"
    ];

  niriOutputFile = pkgs.writeText "niri-outputs.kdl"
    (lib.concatStringsSep "\n" (map renderOutput monitorNames));
in

{
  config = lib.mkIf (builtins.elem "niri" config.my.compositors) {
    provide.my.compositorDisplayProtocol = "wayland";
    programs.niri.enable = true;
    home-manager.extraSpecialArgs.niriOutputFile = niriOutputFile;
    home-manager.sharedModules = [ ./home.nix ];
  };
}
