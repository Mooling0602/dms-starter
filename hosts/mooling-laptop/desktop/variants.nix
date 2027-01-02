{ lib, base, desktops }:

let
  supported = id: builtins.elem id [ "noctalia" "dms" ];
in
assert lib.assertMsg (builtins.length desktops == 1 || lib.all supported desktops)
  "Only Noctalia and DMS support laptop desktop and GPU combinations.";
{
  # Only the base needs a tag. The bootloader already displays child names.
  tags = [ "${base}-intel" ];
  choices = id: lib.optionals (supported id) [
    { gpu = "NVIDIA"; specialisation = "${id}-nvidia"; }
    { gpu = "Intel"; specialisation = if id == base then null else "${id}-intel"; }
  ];
  configure = variant: {
    my.laptopCompositorGpu = lib.mkForce (lib.toLower variant.gpu);
  };
}
