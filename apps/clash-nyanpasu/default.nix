{ config, inputs, lib, pkgs, ... }:

let
  cfg = config.programs.clash-nyanpasu;
  # ARM pins the client and its service separately from the other packages.
  nyanpasu = inputs.nyanpasu or inputs.nix-packages;
in
{
  imports = [ nyanpasu.nixosModules.clash-nyanpasu ];

  programs.clash-nyanpasu = {
    enable = true;
    package = nyanpasu.packages.${pkgs.stdenv.hostPlatform.system}.clash-nyanpasu-nightly;
    service = {
      enable = cfg.enable;
      # The root service can execute cores supplied by this user.
      user = config.my.username;
    };
  };

  # Strict reverse path filtering can drop replies routed through Mihomo TUN.
  networking.firewall.checkReversePath = lib.mkIf cfg.service.enable (lib.mkDefault "loose");
}
