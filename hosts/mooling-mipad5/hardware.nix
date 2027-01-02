{ config, lib, pkgs, inputs, ... }:

let
  nabuPkgs = inputs.nabu-system.nixosConfigurations.nabu.pkgs;
  kernel = inputs.nabu.packages.aarch64-linux.kernel;
in
{
  imports = [
    inputs.nabu.nixosModules.xiaomi-pad-5
    ./iris.nix
  ];

  # == Platform ==============================================================
  nixpkgs.flake.setNixPath = false;
  nixpkgs.flake.setFlakeRegistry = false;

  # == Kernel ================================================================
  # Use the CI derivation, not a rebuild with the host overlays or 6.17 patches.
  boot.kernelPackages = pkgs.linuxPackagesFor kernel;
  assertions = [
    {
      assertion = config.boot.kernelPackages.kernel.drvPath == kernel.drvPath;
      message = "The nabu kernel differs from the pinned CI package. Check kernel patches and overrides.";
    }
  ];
  nix.settings = {
    extra-substituters = [ "https://xiaomi-nabu.cachix.org" ];
    extra-trusted-public-keys = [ "xiaomi-nabu.cachix.org-1:66LXnj7giR9gWfY0T6RXw2ijLx9ebTMsPdxvdD9A5cQ=" ];
  };

  # == Firmware ==============================================================
  # Use the same firmware set as the running generation: the full
  # linux-firmware plus the device blobs package (WCN3990 ath10k, Adreno 640,
  # ADSP/CDSP/modem/venus, CS35L41 and NT36523 firmware).
  hardware.enableRedistributableFirmware = false;
  hardware.firmware = [
    nabuPkgs.linux-firmware
    nabuPkgs.xiaomi-nabu-firmware
  ];
  # Only an explicit device open should start the verified Venus firmware.
  hardware.xiaomi-nabu.iris = {
    firmwareSha256 = "9d4af65d7ede845e900f1b29ff425b7a8e2947056e695e246e58a2091445a085";
    allowFirmwareBoot = true;
    cachedCapture = true;
  };

  # == Hardware quirks =======================================================
  # The generic system module enables thermald, which is x86-only and has no
  # aarch64 build.
  services.thermald.enable = lib.mkForce false;

  boot.kernelModules = [ "uinput" ];

  services.udev.extraRules = ''
    SUBSYSTEM=="rtc", ATTR{name}=="rtc-pm8xxx*", SYMLINK+="rtc", OPTIONS+="link_priority=10"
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
  # QRTR and PD mapping are built in. Keep the existing userspace services
  # instead of also enabling the profile's remoteproc option.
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
