# nix build --offline --no-link --impure -L --file tests/grub-preferences.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.nixosConfigurations.mooling-laptop) pkgs;
  menus = import ./grub-menu.nix;
  native = import ./grub-native.nix;
in
pkgs.runCommand "grub-preferences" {
  nativeBuildInputs = with pkgs; [ dosfstools mtools grub2_efi qemu python3 ];
} ''
  # A disposable FAT image, without host disks, networking or persistent firmware.
  mkfs.fat -C -F 32 -i 12345678 test.img 65536
  mmd -i test.img ::/EFI ::/EFI/BOOT ::/grub
  grub-mkimage -O x86_64-efi -p /grub -o BOOTX64.EFI \
    fat normal serial terminal test loadenv echo halt search search_fs_uuid
  mcopy -i test.img BOOTX64.EFI ::/EFI/BOOT/
  mcopy -i test.img -s ${native}/kernels ::/
  python -IB ${./grub-preferences.py} ${menus} ${pkgs.OVMF.fd}/FV/OVMF.fd ${native}
  touch "$out"
''
