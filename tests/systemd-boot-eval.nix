# From the repository root, with both platform inputs cached:
# nix eval --offline --impure --json --file tests/systemd-boot-eval.nix
let
  root = toString ../.;
  x86 = builtins.getFlake root;
  arm = builtins.getFlake (root + "?dir=platforms/aarch64-linux");
  # Exercise the laptop fallback without changing its configured GRUB backend.
  laptop = (x86.nixosConfigurations.mooling-laptop.extendModules {
    modules = [ { my.bootloader = x86.inputs.nixpkgs.lib.mkForce "systemd-boot"; } ];
  }).config;
  tablet = arm.nixosConfigurations.mooling-mipad5.config;
  tabletBoth = (arm.nixosConfigurations.mooling-mipad5.extendModules {
    modules = [ { my.compositors = [ "umbriel" "niri" ]; } ];
  }).config;
  check = c:
    assert c.my.bootloader == "systemd-boot";
    assert c.system.boot.loader.id == c.my.bootloader;
    assert c.boot.loader.systemd-boot.enable;
    assert c.boot.loader.systemd-boot.configurationLimit == 10;
    assert c.boot.loader.timeout == 5;
    toString c.system.build.installBootLoader;
in
{
  laptop =
    assert laptop.boot.loader.efi.efiSysMountPoint == "/boot";
    assert laptop.boot.loader.efi.canTouchEfiVariables;
    assert !laptop.boot.loader.systemd-boot.installDeviceTree;
    assert laptop.my.laptopCompositorGpu == "intel";
    check laptop;
  variants = builtins.mapAttrs (_: child: check child.configuration) laptop.specialisation;
  tablet = let sd = tablet.boot.loader.systemd-boot; in
    assert !tablet.my.multipleDesktops && tablet.my.desktop == "noctalia";
    assert tablet.my.desktopLayer == tablet.my.desktop;
    assert tablet.specialisation == { } && tablet.provide.my.bootProfiles == [ ];
    assert tablet.boot.loader.efi.efiSysMountPoint == "/boot/efi";
    assert !tablet.boot.loader.efi.canTouchEfiVariables;
    assert sd.installDeviceTree;
    assert tablet.hardware.deviceTree.name == "qcom/sm8150-xiaomi-nabu.dtb";
    assert sd.extraFiles ? "EFI/systemd/drivers/GopRotate_aa64.efi";
    assert sd.extraFiles ? "EFI/Android/Reboot2Android.efi";
    assert builtins.elem "efi /EFI/Android/Reboot2Android.efi"
      (arm.inputs.nixpkgs.lib.splitString "\n" sd.extraEntries."android.conf");
    check tablet;
  tablet-two-sessions =
    assert tabletBoth.specialisation == { } && tabletBoth.provide.my.bootProfiles == [ ];
    assert tabletBoth.services.displayManager.noctalia-greeter.enable;
    assert tabletBoth.services.displayManager.defaultSession == "umbriel";
    assert builtins.sort builtins.lessThan tabletBoth.services.displayManager.sessionData.sessionNames == [ "niri" "umbriel" ];
    check tabletBoth;
}
