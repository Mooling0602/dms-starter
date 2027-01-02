# nix build --offline --no-link --impure -L --file tests/grub-preferences.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.nixosConfigurations.mooling-laptop) pkgs;
  menus = import ./grub-menu.nix;
in
pkgs.runCommand "grub-preferences" {
  nativeBuildInputs = with pkgs; [ dosfstools mtools grub2_efi qemu python3 ];
} ''
  # A disposable FAT image, without host disks, networking or persistent firmware.
  mkfs.fat -C -F 32 test.img 65536
  mmd -i test.img ::/EFI ::/EFI/BOOT ::/grub
  grub-mkimage -O x86_64-efi -p /grub -o BOOTX64.EFI \
    fat normal serial terminal test loadenv echo halt
  mcopy -i test.img BOOTX64.EFI ::/EFI/BOOT/
  python -IB ${./grub-preferences.py} ${menus} ${pkgs.OVMF.fd}/FV/OVMF.fd
  touch "$out"
''
