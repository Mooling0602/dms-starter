{ config, lib, pkgs, ... }:

let
  # v4l_id opens the node before a user can inspect the boot logs. Keep the
  # stock rule for other devices and fail the build if its probe changes.
  rules = "${config.systemd.package}/lib/udev/rules.d";
  probe = ''IMPORT{program}="v4l_id $devnode"'';
  guardedProbe = ''ATTR{name}!="qcom-iris-*", ${probe}'';
  # Do not grant the active seat an ACL or leave access to the video group.
  seat = ''SUBSYSTEM=="video4linux", TAG+="uaccess"'';
  guardedSeat = ''SUBSYSTEM=="video4linux", ATTR{name}!="qcom-iris-*", TAG+="uaccess"'';
  rootOnly = ''SUBSYSTEM=="video4linux", ATTR{name}=="qcom-iris-*", OWNER:="root", GROUP:="root", MODE:="0600"'';
  guardedRules = pkgs.runCommand "nabu-iris-udev" { } ''
    mkdir -p "$out/etc/udev/rules.d"
    cd "$out/etc/udev/rules.d"
    substitute ${rules}/60-persistent-v4l.rules 60-persistent-v4l.rules \
      --replace-fail '${probe}' '${guardedProbe}'
    substitute ${rules}/70-uaccess.rules 70-uaccess.rules \
      --replace-fail '${seat}' '${guardedSeat}'
    echo '${rootOnly}' > 69-nabu-iris.rules
  '';
in
{
  # Keep the normal graphical login and audio session, but skip video monitors.
  services.pipewire.wireplumber.extraConfig."99-nabu-iris" = {
    "wireplumber.profiles".main."hardware.video-capture" = "disabled";
  };

  # NixOS copies rules in package order. Check the final merged rules too.
  services.udev.packages = lib.mkAfter [ guardedRules ];
  system.checks = [
    (pkgs.runCommand "nabu-iris-check-udev" { } ''
      cd ${config.environment.etc."udev/rules.d".source}
      test "$(grep -hF v4l_id -- *.rules)" = '${guardedProbe}'
      test "$(grep -h 'video4linux.*uaccess' -- *.rules)" = '${guardedSeat}'
      grep -Fxq '${rootOnly}' 69-nabu-iris.rules
      touch "$out"
    '')
  ];
}
