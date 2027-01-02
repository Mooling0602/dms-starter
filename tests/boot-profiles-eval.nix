# nix eval --offline --impure --json --file tests/boot-profiles-eval.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.inputs.nixpkgs) lib;
  inherit (flake.nixosConfigurations) mooling-laptop vmware;
  single = (mooling-laptop.extendModules {
    modules = [ { my.multipleDesktops = false; } ];
  }).config;
  multi = (vmware.extendModules {
    modules = [ {
      my.multipleDesktops = lib.mkForce true;
      my.enabledDesktopLists = [ "dms" "noctalia" ];
    } ];
  }).config;
  profiles = multi.provide.my.bootProfiles;
  check = c: count:
    assert lib.all (a: a.assertion) c.assertions;
    assert c.system.boot.loader.id == "grub";
    assert builtins.length (lib.concatMap (p: p.variants) c.provide.my.bootProfiles) == count;
    assert (c.boot.loader.grub.extraInstallCommands != "") == (count > 0);
    assert lib.all (s: s.configuration.provide.my.bootProfiles == [ ]
      && s.configuration.boot.loader.grub.extraInstallCommands == "") (builtins.attrValues c.specialisation);
    true;

  # Exercise the actual option types and assertions without instantiating a
  # complete NixOS system for every invalid manifest.
  validFor = childDesktop: manifest: let
    result = lib.evalModules {
      modules = [ ../definition/bootloader.nix ({ lib, ... }: {
        options = {
          assertions = lib.mkOption { type = lib.types.listOf lib.types.attrs; default = [ ]; };
          my.desktop = lib.mkOption { default = "noctalia"; };
          specialisation = lib.mkOption { default.dms.configuration.my.desktopLayer = childDesktop; };
        };
        config.provide.my.bootProfiles = manifest;
      }) ];
    };
  in lib.all (a: a.assertion) result.config.assertions;
  valid = validFor "dms";
  base = builtins.head profiles;
  dms = builtins.elemAt profiles 1;
  variant = gpu: specialisation: { inherit gpu specialisation; };
  combined = variants: [ (base // { inherit variants; }) ];
in
{
  native = check vmware.config 0;
  desktops =
    assert profiles == [
      { id = "noctalia"; title = "Noctalia"; variants = [ (variant null null) ]; }
      { id = "dms"; title = "DankMaterialShell"; variants = [ (variant null "dms") ]; }
    ];
    assert builtins.attrNames multi.specialisation == [ "dms" ];
    assert multi.specialisation.dms.configuration.my.desktopLayer == "dms";
    assert valid profiles;
    check multi 2;
  gpus = check single 2;
  desktops-and-gpus = let c = mooling-laptop.config; in
    assert c.boot.loader.grub.efiSupport && !c.boot.loader.grub.efiInstallAsRemovable;
    assert !c.boot.loader.efi.canTouchEfiVariables;
    check c 4;
  gpu-mismatch = let
    wrong = (mooling-laptop.extendModules {
      modules = [ { my.laptopCompositorGpu = "nvidia"; } ];
    }).config;
  in assert lib.any (a: !a.assertion && lib.hasInfix "my.laptopCompositorGpu" a.message) wrong.assertions; true;
  invalid = assert lib.all (p: !valid p) [
    [ dms ]
    [ base base dms ]
    [ dms base ]
    [ base ]
    [ base dms (dms // { id = "third"; }) ]
    [ base (dms // { variants = [ (variant null "unknown") ]; }) ]
    [ base (dms // { id = "wrong-desktop"; }) ]
  ]; true;
  invalid-choices = assert lib.all (p: !(validFor "noctalia" p)) [
    [ base (dms // { id = "noctalia"; }) ]
    (combined [ (variant null null) (variant "Intel" "dms") ])
    (combined [ (variant "Intel" null) (variant "Intel" "dms") ])
  ]; true;
}
