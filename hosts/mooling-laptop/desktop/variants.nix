{ lib, base, desktops, child }:

let
  titles = { noctalia = "Noctalia"; dms = "DankMaterialShell"; };
  # Keep the native single entry for desktops without renderer selection.
  profiles =
    assert lib.assertMsg (builtins.length desktops == 1 || lib.all (id: titles ? ${id}) desktops)
      "Only Noctalia and DMS support laptop desktop and GPU combinations.";
    if !(titles ? ${base}) then [ ] else map (id: {
      inherit id;
      title = titles.${id};
      variants = [
        { gpu = "NVIDIA"; specialisation = "${id}-nvidia"; }
        { gpu = "Intel"; specialisation = if id == base then null else "${id}-intel"; }
      ];
    }) desktops;

  children = profile: map (variant:
    lib.nameValuePair variant.specialisation {
      configuration = lib.recursiveUpdate (child profile.id) {
        my.laptopCompositorGpu = lib.mkForce (lib.toLower variant.gpu);
      };
    }
  ) (builtins.filter (v: v.specialisation != null) profile.variants);
in
{
  # Only the base needs a tag. The bootloader already displays child names.
  system.nixos.tags = lib.optional (titles ? ${base}) "${base}-intel";
  provide.my.bootProfiles = profiles;
  specialisation = builtins.listToAttrs (lib.concatMap children profiles);
}
