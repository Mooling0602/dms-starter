{ lib, pkgs, ... }:

# Magical cat, meow~
# No more limitations for your internet access with it.

{
  environment.systemPackages = [ pkgs.clash-verge-rev ];

  programs.clash-verge = {
    enable = true;
    serviceMode = true;
    tunMode = true;
  };

  systemd.services.clash-verge = {
    environment.XDG_STATE_HOME = "/run";
    serviceConfig = {
      RuntimeDirectory = lib.mkForce [
        "clash-verge-rev"
        "clash-verge-service"
      ];
      RuntimeDirectoryPreserve = "restart";
    };
  };

  systemd.tmpfiles.rules = [
    "r /var/lib/clash-verge-service/desired-state.json"
  ];
}
