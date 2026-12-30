# The pinned NixOS-for-nabu snapshot that produced the currently running
# generation. Its evaluated kernelPackages and device packages are reused on
# this host so the Linux 6.17.0-sm8150 kernel closure already in /nix/store is
# not rebuilt.
{
  nabu-system = {
    url = "github:Mooling0602/nabu-nixos-wm/f1e7199f9faad625d4ffa7af666b149f6154d621";
  };
}
