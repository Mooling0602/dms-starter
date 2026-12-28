{ config, lib, pkgs, ... }:

{
  # The optional application module may be absent.
  systemd.services.mihomo-upnp-bypass = lib.mkIf (config.programs.clash-nyanpasu.service.enable or false) {
    description = "Add routing rules to bypass Mihomo TUN for UPnP/SSDP";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.runtimeShell} -c \"${pkgs.iproute2}/bin/ip rule add from 192.168.6.236 to 192.168.6.0/24 lookup main priority 8997 || true ; ${pkgs.iproute2}/bin/ip rule add to 239.255.255.250/32 lookup main priority 8998 || true\"";
      ExecStop = "${pkgs.runtimeShell} -c \"${pkgs.iproute2}/bin/ip rule del priority 8997 || true ; ${pkgs.iproute2}/bin/ip rule del priority 8998 || true\"";
    };
    wantedBy = [ "multi-user.target" ];
  };
}
