# nix eval --offline --impure --json --file tests/laptop-desktops-eval.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.inputs.nixpkgs) lib;
  laptop = flake.nixosConfigurations.mooling-laptop;
  withOptions = my: (laptop.extendModules { modules = [ { inherit my; } ]; }).config;
  withList = ids: withOptions { enabledDesktopLists = lib.mkForce ids; };
  # Swap the static host declaration, not the already imported implementation.
  dmsBase = multipleDesktops: (laptop.extendModules {
    modules = [ {
      disabledModules = [ (flake.outPath + "/hosts/mooling-laptop/desktop/default.nix") ];
      imports = [ (import (flake.outPath + "/modules/desktop/selection.nix") {
        my.desktop = "dms";
        my.multipleDesktops = multipleDesktops;
        my.enabledDesktopLists = [ "noctalia" "dms" ];
        variants = import (flake.outPath + "/hosts/mooling-laptop/desktop/variants.nix");
      }) ];
    } ];
  }).config;
  check = base: desktop: gpu: name:
    let
      c = if name == null then base else base.specialisation.${name}.configuration;
      dm = c.services.displayManager;
      hm = c.home-manager.users.${c.my.username};
      files = hm.xdg.configFile;
      services = hm.systemd.user.services;
      pam = c.security.pam.services;
      noctalia = desktop == "noctalia";
      sessions = if noctalia then [ "umbriel" "niri" ] else [ "niri" ];
      profile = lib.findFirst (p: p.id == desktop) null base.provide.my.bootProfiles;
      choice = lib.findFirst (v: v.gpu == gpu) null profile.variants;
    in
    assert choice.specialisation == name;
    assert c.isSpecialisation == (name != null);
    assert c.my.desktop == base.my.desktop && c.my.multipleDesktops == base.my.multipleDesktops;
    assert (lib.hasPrefix "${base.my.desktop}-intel-" c.system.nixos.label) == (name == null);
    assert !c.isSpecialisation || (c.specialisation == { } && c.provide.my.bootProfiles == [ ]);
    assert c.my.desktopLayer == desktop && c.my.laptopCompositorGpu == lib.toLower gpu;
    assert c.my.compositors == sessions && c.my.defaultCompositor == builtins.head sessions;
    assert lib.sort builtins.lessThan dm.sessionData.sessionNames == lib.sort builtins.lessThan sessions;
    assert dm.noctalia-greeter.enable == noctalia && dm.dux-greeter.enable == !noctalia;
    assert c.programs.niri.enable && c.programs.umbriel.enable == noctalia;
    assert (pam ? noctalia-lock) == noctalia && (pam ? dankshell) == !noctalia;
    assert (services ? noctalia) == noctalia && (services ? dms) == !noctalia;
    assert (services ? dsearch) == !noctalia && services ? niri-input-portal;
    assert (hm.xdg.portal.config ? umbriel) == noctalia;
    assert (files ? "niri/config.kdl") == noctalia && (files ? niri-config-dms) == !noctalia;
    assert (files ? "umbriel/config.toml") == noctalia && (files ? "dms/settings.json") == !noctalia;
    assert (hm.home.activation ? saveWritableQt6ct) == noctalia;
    assert (hm.home.activation ? restoreWritableQt6ct) == !noctalia;
    assert (hm.home.activation ? seedDmsSession) == !noctalia;
    assert lib.all (a: a.assertion) (c.assertions ++ hm.assertions);
    true;
  checkMenu = base: ids:
    let
      profiles = base.provide.my.bootProfiles;
      targets = lib.concatMap (p: map (v: v.specialisation) p.variants) profiles;
    in
    assert base.my.desktop == builtins.head ids && base.my.desktopLayer == base.my.desktop;
    assert base.my.multipleDesktops == (builtins.length ids > 1);
    assert map (p: p.id) profiles == ids;
    assert lib.all (p: map (v: v.gpu) p.variants == [ "NVIDIA" "Intel" ]) profiles;
    assert lib.allUnique targets && builtins.elem null targets;
    assert lib.sort builtins.lessThan (lib.remove null targets) == builtins.attrNames base.specialisation;
    lib.all (id: check base id "Intel" (if id == base.my.desktop then null else "${id}-intel")
      && check base id "NVIDIA" "${id}-nvidia") ids;
  rejected = ids: !(builtins.tryEval (builtins.attrNames (withList ids).specialisation)).success;
in
{
  default = checkMenu laptop.config [ "noctalia" "dms" ];
  reordered = assert (withList [ "dms" "noctalia" ]).provide.my.bootProfiles == laptop.config.provide.my.bootProfiles; true;
  dms-base = checkMenu (dmsBase true) [ "dms" "noctalia" ];
  dms-single = checkMenu (dmsBase false) [ "dms" ];
  single = checkMenu (withOptions { multipleDesktops = false; }) [ "noctalia" ];
  ignored-list = assert builtins.attrNames (withOptions {
    multipleDesktops = false;
    enabledDesktopLists = lib.mkForce (throw "disabled list evaluated");
  }).specialisation == [ "noctalia-nvidia" ]; true;
  invalid-lists = assert lib.all rejected [
    [ ] [ "noctalia" ] [ "noctalia" "noctalia" ] [ "dms" "kde-plasma" ]
    [ "noctalia" "unknown" ] [ "noctalia" "kde-plasma" ]
  ]; true;
}
