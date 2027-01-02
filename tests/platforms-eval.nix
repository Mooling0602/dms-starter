# From the repository root: nix eval --impure --json --file tests/platforms-eval.nix
let
  root = "path:" + toString ../.;
  entries = import ../platforms;
  systems = builtins.attrNames entries;
  load = system:
    let dir = entries.${system}; in
    builtins.getFlake (root + (if dir == "." then "" else "?dir=${dir}"));
  x86 = load "x86_64-linux";
  arm = load "aarch64-linux";
  tablet = arm.nixosConfigurations.mooling-mipad5;
  inherit (tablet) config pkgs;
  inherit (arm.inputs.nixpkgs) lib;
  checkEntry = system: dir:
    let
      flake = load system;
      declarations = import ../inputs.nix system;
      lock = builtins.fromJSON (builtins.readFile (../. + "/${dir}/flake.lock"));
      hosts = flake.nixosConfigurations;
    in
    assert (import (../. + "/${dir}/flake.nix")).inputs == declarations;
    assert builtins.attrNames lock.nodes.${lock.root}.inputs == builtins.attrNames declarations;
    assert builtins.attrNames flake.packages == systems;
    assert builtins.attrNames flake.checks == systems;
    assert builtins.all (s: flake.packages.${s} ? write-flake && flake.checks.${s} ? check-flake-file) systems;
    assert builtins.all (h: h.pkgs.stdenv.hostPlatform.system == system) (builtins.attrValues hosts);
    true;
in
(builtins.mapAttrs checkEntry entries) // {
  host-routing =
    let
      dirs = builtins.readDir ../hosts;
      expected = builtins.filter (n: dirs.${n} == "directory" && builtins.pathExists ../hosts/${n}/default.nix)
        (builtins.attrNames dirs);
      exported = lib.concatMap (s: builtins.attrNames (load s).nixosConfigurations) systems;
    in
    assert builtins.sort builtins.lessThan exported == expected;
    assert x86.nixosConfigurations ? mooling-laptop && x86.nixosConfigurations ? vmware;
    assert arm.nixosConfigurations ? mooling-mipad5;
    true;
  isolated-inputs =
    let
      exclusive = owner: other: names:
        builtins.all (name: builtins.hasAttr name owner.inputs && !(builtins.hasAttr name other.inputs)) names;
    in
    assert exclusive arm x86 [ "nabu" "nabu-system" ];
    assert exclusive x86 arm [ "codex-desktop" ];
    assert arm.inputs ? deepseek-harness-linux && x86.inputs ? deepseek-harness-linux;
    true;
  tablet-dsh =
    let
      user = config.home-manager.users.${config.my.username};
      upstream = arm.inputs.deepseek-harness-linux.packages.aarch64-linux;
      installed = map (p: p.outPath) user.home.packages;
    in
    assert builtins.elem upstream.deepseek-harness-git.outPath installed;
    assert builtins.elem upstream.deepseek-harness-desktop.outPath installed;
    assert builtins.elem "deepseek-harness" user.programs.noctalia.settings.shell.launcher.pinned;
    true;
  tablet-desktop =
    let
      user = config.home-manager.users.${config.my.username};
      upstream = arm.inputs.umbriel.packages.aarch64-linux;
    in
    assert !(user.programs ? codexDesktopLinux);
    assert !(user.systemd.user.services ? wps-update-dialog-guard);
    assert config.programs.umbriel.package.drvPath == upstream.default.drvPath;
    assert config.programs.umbriel.portalPackage.drvPath == upstream.xdg-desktop-portal-umbriel.drvPath;
    true;
  tablet-kernel =
    let
      ci = arm.inputs.nabu.packages.aarch64-linux.kernel;
      kernel = config.boot.kernelPackages.kernel;
      loader = config.boot.bootspec.extensions."org.nixos.systemd-boot";
    in
    assert kernel.drvPath == ci.drvPath && kernel.modDirVersion == "7.4.0-krjy";
    assert config.boot.loader.systemd-boot.installDeviceTree;
    assert loader.devicetree == "${ci}/dtbs/qcom/sm8150-xiaomi-nabu.dtb";
    assert !config.boot.initrd.includeDefaultModules;
    assert builtins.elem "https://xiaomi-nabu.cachix.org" config.nix.settings.extra-substituters;
    true;
  tablet-iris =
    let
      iris = config.hardware.xiaomi-nabu.iris;
      video = config.services.pipewire.wireplumber.extraConfig."99-nabu-iris";
      checks = map (check: check.name) config.system.checks;
    in
    assert builtins.attrNames config.specialisation == [ ];
    assert iris.firmwareSha256 != null && iris.allowFirmwareBoot && iris.cachedCapture;
    assert builtins.elem "nabu-check-venus" checks && builtins.elem "nabu-iris-check-udev" checks;
    assert config.environment.etc."modprobe.d/nabu-iris.conf".text ==
      "options qcom_iris allow_fw_boot=1 cached_capture=1\n";
    assert config.systemd.defaultUnit == "graphical.target" && config.systemd.services.greetd.enable;
    assert config.systemd.user.services.wireplumber.enable;
    assert video."wireplumber.profiles".main."hardware.video-capture" == "disabled";
    true;
  tablet-audio =
    let
      profile = pkgs.callPackage (arm.inputs.nabu + "/ucm.nix") { manageSpeaker = true; };
      pw = config.services.pipewire;
      extra = pw.wireplumber.extraConfig;
      services = config.systemd.user.services;
      ucm = services.wireplumber.environment.ALSA_CONFIG_UCM2;
      rules = extra."40-nabu"."monitor.alsa.rules";
      rule = builtins.head rules;
      volumes = rule.actions.update-props;
    in
    assert pw.enable && pw.audio.enable && pw.wireplumber.enable && pw.alsa.enable && pw.pulse.enable;
    assert config.hardware.xiaomi-nabu.audio.ucmPackage.outPath == profile.outPath;
    assert !(config.systemd.services ? nabu-speaker-route);
    assert !(extra ? "51-nabu-route-volumes");
    assert lib.hasSuffix "/share/alsa/ucm2" ucm;
    assert services.pipewire.environment.ALSA_CONFIG_UCM2 == ucm;
    assert !(config.environment.etc ? "xdg/wireplumber/wireplumber.conf.d/51-nabu-speaker.conf");
    assert builtins.length rules == 1;
    assert rule.matches == [ { "device.name" = "alsa_card.platform-sound"; } ];
    assert volumes."device.routes.default-sink-volume" == 0.25 * 0.25 * 0.25;
    assert volumes."device.routes.default-source-volume" == 1.0;
    true;
  tablet-keyring =
    let
      pam = config.security.pam.services;
      rules = pam.passwd.rules.password;
    in
    assert config.users.users.${config.my.username}.initialPassword == null;
    assert config.services.oo7.enable && !config.services.gnome.gnome-keyring.enable;
    assert builtins.elem pkgs.gcr_3 config.services.dbus.packages;
    assert pam.login.oo7.enable;
    assert rules.unix.enable && rules.unix.control == "requisite";
    assert rules.oo7.enable && rules.oo7.control == "optional";
    assert rules.unix.order < rules.oo7.order;
    true;
  tablet-nyanpasu =
    let
      cfg = config.programs.clash-nyanpasu;
      services = config.systemd.services;
    in
    assert cfg.enable && cfg.service.enable && cfg.service.user == config.my.username;
    assert cfg.package.outPath == arm.inputs.nix-packages.packages.aarch64-linux.clash-nyanpasu-nightly.outPath;
    assert config.users.groups.nyanpasu.members == [ config.my.username ];
    assert services ? elaina-nyanpasu-service;
    assert !(services ? mihomo-upnp-bypass) && !(services ? mihomo-ipv6-bypass);
    true;
}
