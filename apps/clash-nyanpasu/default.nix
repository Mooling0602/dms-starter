{ config, inputs, lib, pkgs, ... }:

let
  cfg = config.programs.clash-nyanpasu;
in
{
  imports = [ inputs.nix-packages.nixosModules.clash-nyanpasu ];

  programs.clash-nyanpasu = {
    enable = true;
    package = inputs.nix-packages.packages.${pkgs.stdenv.hostPlatform.system}.clash-nyanpasu-nightly;
    service = {
      enable = cfg.enable;
      # The root service can execute cores supplied by this user.
      user = config.my.username;
    };
  };

  # Strict reverse path filtering can drop replies routed through Mihomo TUN.
  networking.firewall.checkReversePath = lib.mkIf cfg.service.enable (lib.mkDefault "loose");
}
