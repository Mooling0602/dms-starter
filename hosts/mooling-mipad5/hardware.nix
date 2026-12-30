{ config, lib, pkgs, inputs, ... }:

let
  # Device-specific packages and the already-built kernel closure come from
  # the pinned NixOS-for-nabu snapshot (see ./input.nix).
  nabu = inputs.nabu-system.nixosConfigurations.nabu;
  nabuPkgs = nabu.pkgs;
in
{
  # == Platform ==============================================================
  nixpkgs.hostPlatform = "aarch64-linux";
  nixpkgs.flake.setNixPath = false;
  nixpkgs.flake.setFlakeRegistry = false;

  # == Kernel ================================================================
  # Reuse the evaluated kernelPackages from the running generation. The
  # kernel derivation (v6.17.0-sm8150, nixos-for-nabu patches included) is
  # already in /nix/store, so no kernel compile is needed.
  boot.kernelPackages = lib.mkForce nabu.config.boot.kernelPackages;

  # == Firmware ==============================================================
  # Use the same firmware set as the running generation: the full
  # linux-firmware plus the device blobs package (WCN3990 ath10k, Adreno 640,
  # ADSP/CDSP/modem/venus, CS35L41 and NT36523 firmware).
  hardware.enableRedistributableFirmware = false;
  hardware.wirelessRegulatoryDatabase = true;
  hardware.firmware = [
    nabuPkgs.linux-firmware
    nabuPkgs.xiaomi-nabu-firmware
  ];

  # Mesa/Vulkan and firmware/udev rules for the Adreno 640 on aarch64.
  hardware.graphics.enable = lib.mkDefault true;

  # == Hardware quirks =======================================================
  # The generic system module enables thermald, which is x86-only and has no
  # aarch64 build.
  services.thermald.enable = lib.mkForce false;

  boot.kernelModules = [ "uinput" ];

  services.udev.extraRules = ''
    SUBSYSTEM=="rtc", KERNEL=="rtc1", SYMLINK+="rtc", OPTIONS+="link_priority=10"
    KERNEL=="uinput", SUBSYSTEM=="misc", MODE="0660", GROUP="input"
  '';

  # == Networking ============================================================
  networking.networkmanager = {
    enable = lib.mkDefault true;
    wifi.backend = "iwd";
  };
  networking.wireless.enable = false;

  # == Remote access =========================================================
  services.openssh.settings = {
    PermitRootLogin = "prohibit-password";
    PasswordAuthentication = true;
  };

  # == Qualcomm remoteproc services ==========================================
  # Linux 6.17 provides the QRTR name service and PD mapper in-kernel; userspace
  # only runs rmtfs and tqftpserv, matching the Fedora preset.
  systemd.services.rmtfs = {
    description = "Qualcomm remotefs service";
    before = [ "NetworkManager.service" ];
    wantedBy = [ "multi-user.target" ];
    unitConfig.ConditionPathExists = "/dev/qcom_rmtfs_mem1";
    serviceConfig = {
      ExecStart = "${nabuPkgs.rmtfs}/bin/rmtfs -r -P -s";
      Restart = "always";
      RestartSec = "1";
    };
  };

  systemd.services.tqftpserv = {
    description = "QRTR TFTP service";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${nabuPkgs.tqftpserv}/bin/tqftpserv";
      Restart = "always";
    };
  };

  # == Audio (quad speakers, CS35L41 amplifiers) =============================
  # WirePlumber/ACP has no working UCM for this card yet, so bypass UCM and
  # arm the TDM route directly at boot, as in the running NixOS generation.
  systemd.services.nabu-speaker-route = {
    description = "Enable nabu speaker route (CS35L41)";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-udevd.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "nabu-speaker-route" ''
        AMIXER=${nabuPkgs.alsa-utils}/bin/amixer
        i=0
        while [ $i -lt 25 ]; do
          $AMIXER -c0 cget "name='QUAT_TDM_RX_0 Audio Mixer MultiMedia1'" >/dev/null 2>&1 && break
          sleep 1
          i=$((i+1))
        done
        $AMIXER -c0 cset "name='QUAT_TDM_RX_0 Audio Mixer MultiMedia1'" 1
        for a in BR TR BL TL; do
          $AMIXER -c0 cset "name='$a PCM Soft Ramp'" 4ms
          $AMIXER -c0 cset "name='$a Analog PCM Volume'" 5
        done
      '';
    };
  };

  environment.etc."xdg/wireplumber/wireplumber.conf.d/51-nabu-speaker.conf".text = ''
    monitor.alsa.rules = [
      {
        matches = [
          { device.name = "alsa_card.platform-sound" }
        ]
        actions = {
          update-props = {
            api.alsa.pcm = "hw:0,0"
            api.alsa.use-ucm = false
            node.name = "nabu-speakers"
            node.description = "内置扬声器 (CS35L41)"
            audio.format = "S16LE"
            audio.rate = 48000
            audio.channels = 2
            audio.position = [ FL FR ]
          }
        }
      }
    ]
  '';

  # == Wi-Fi shutdown quirk ==================================================
  # ath10k_snoc hangs the platform on warm reboot if left loaded.
  systemd.services.ath10k-shutdown = {
    description = "Nabu - Disable WiFi Modules on Shutdown";
    after = [ "network.target" "graphical.target" ];
    wantedBy = [ "default.target" ];
    restartIfChanged = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.coreutils}/bin/true";
      ExecStop = "${pkgs.kmod}/bin/rmmod ath10k_snoc ath10k_core";
    };
  };

  # == Memory and power ======================================================
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 100;
  };

  powerManagement.enable = true;

  # Neither suspend nor power-off on the tablet power key; the compositor and
  # kernel own screen on/off. This is the running generation's workaround.
  services.logind.settings.Login.HandlePowerKey = "ignore";
}
