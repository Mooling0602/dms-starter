# Imports precede NixOS option evaluation. Read the base import from the same
# host declaration that supplies my.desktop, never from the module fixpoint.
{ my, variants ? null }:
{ config, hostname, lib, ... }:

let
  implementations = import ./implementations.nix;
  titles = { noctalia = "Noctalia"; dms = "DankMaterialShell"; kde-plasma = "KDE Plasma"; };
  modulesFor = id:
    let extension = ../../hosts + "/${hostname}/desktop/${id}/default.nix";
    in [ implementations.${id} ] ++ lib.optional (builtins.pathExists extension) extension;

  cfg = config.my;
  base = cfg.desktop;
  enabled = cfg.enabledDesktopLists;
  desktops =
    assert lib.assertMsg (base == my.desktop)
      "Set my.desktop in the host's static desktop declaration, not a later override.";
    if !cfg.multipleDesktops then [ base ] else
    assert lib.assertMsg (builtins.length enabled >= 2 && lib.allUnique enabled)
      "my.enabledDesktopLists needs at least two distinct desktops without duplicates. Set my.multipleDesktops = false for one desktop.";
    assert lib.assertMsg (builtins.elem base enabled)
      "my.enabledDesktopLists must include my.desktop.";
    assert lib.assertMsg (lib.all (id: implementations ? ${id}) enabled)
      "my.enabledDesktopLists contains an unregistered desktop.";
    [ base ] ++ lib.remove base enabled;

  # Without a renderer selector, only a change of desktop needs a child.
  policy = if variants != null then variants { inherit lib base desktops; } else {
    choices = id: [ { gpu = null; specialisation = if id == base then null else id; } ];
  };
  profiles = map (id: {
    inherit id;
    title = titles.${id} or id;
    variants = policy.choices id;
  }) desktops;
  publish = builtins.length profiles > 1 || builtins.length (builtins.head profiles).variants > 1;

  children = profile: let replace = profile.id != base; in map (variant:
    lib.nameValuePair variant.specialisation {
      configuration = {
        disabledModules = lib.optionals replace (modulesFor base);
        imports = lib.optionals replace (modulesFor profile.id)
          ++ lib.optional (policy ? configure) (policy.configure variant);
        my.desktopLayer = profile.id;
      };
    }
  ) (builtins.filter (v: v.specialisation != null) profile.variants);
in
assert lib.assertMsg (implementations ? ${my.desktop}) "my.desktop must name a registered desktop.";
{
  imports = modulesFor my.desktop;
  config = lib.mkMerge [
    { inherit my; }
    { my.desktopLayer = lib.mkDefault base; }
    (lib.mkIf (!config.isSpecialisation && publish) {
      system.nixos.tags = policy.tags or [ ];
      provide.my.bootProfiles = profiles;
      specialisation = builtins.listToAttrs (lib.concatMap children profiles);
    })
  ];
}
