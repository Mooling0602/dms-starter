# nix build --offline --no-link --impure -L --file tests/grub-efi.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.inputs) nixpkgs;
  inherit (nixpkgs) lib;
  inherit (flake.nixosConfigurations.mooling-laptop) pkgs;
  profiles = flake.nixosConfigurations.mooling-laptop.config.provide.my.bootProfiles;
  children = lib.concatMap (p: map (v: {
    name = v.specialisation;
    value.configuration = {
      my.desktopLayer = p.id;
      boot.kernelParams = [ "fixture.target=${v.specialisation}" ];
    };
  }) (builtins.filter (v: v.specialisation != null) p.variants)) profiles;

  # Use the real boot module, with small headless systems instead of GPU drivers.
  generation = number: (lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      (nixpkgs + "/nixos/modules/profiles/minimal.nix")
      ../definition/bootloader.nix
      ../modules/system/bootloader
      ({ config, ... }: {
        options.my = {
          desktop = lib.mkOption { default = "noctalia"; };
          desktopLayer = lib.mkOption { default = config.my.desktop; };
        };
        config = {
          my.bootloader = "grub";
          provide.my.bootProfiles = lib.mkIf (!config.isSpecialisation) profiles;
          specialisation = builtins.listToAttrs children;
          system.stateVersion = "26.05";
          system.nixos.label = "efi-test-${number}";
          networking.hostName = "grub-test";
          networking.useDHCP = false;
          boot.loader.grub.efiSupport = true;
          boot.loader.timeout = 2;
          boot.initrd.availableKernelModules = [ "virtio_pci" "virtio_blk" ];
          boot.kernelParams = [ "console=ttyS0,115200" "fixture.generation=${number}" ]
            ++ lib.optional (!config.isSpecialisation) "fixture.target=noctalia-intel";
          fileSystems = {
            "/" = { device = "/dev/vda2"; fsType = "btrfs"; options = [ "subvol=@" ]; };
            "/nix" = { device = "/dev/vda2"; fsType = "btrfs"; options = [ "subvol=@nix" ]; };
            "/boot" = { device = "/dev/vda1"; fsType = "vfat"; options = [ "umask=0077" ]; };
          };
          systemd.services.efi-test = {
            wantedBy = [ "multi-user.target" ];
            after = [ "local-fs.target" "systemd-boot-random-seed.service" ];
            path = with pkgs; [ coreutils gnugrep util-linux grub2_efi systemd efibootmgr config.nix.package ];
            serviceConfig = {
              Type = "oneshot";
              StandardOutput = "tty";
              StandardError = "tty";
              TTYPath = "/dev/ttyS0";
              ExecStart = "${pkgs.bash}/bin/bash /fixture/check";
            };
          };
        };
      })
    ];
  }).config.system.build;
  first = generation "1";
  second = generation "2";
  closure = pkgs.closureInfo {
    rootPaths = [ first.toplevel second.toplevel first.installBootLoader second.installBootLoader ];
  };
  firmware = "${pkgs.OVMF.fd}/FV";
in
pkgs.vmTools.runInLinuxVM (pkgs.runCommand "grub-efi-boot" {
  nativeBuildInputs = with pkgs; [ btrfs-progs dosfstools util-linux ];
  memSize = 2048;
  QEMU_OPTS = "-nic none -smp 2 -drive file=guest.raw,format=raw,if=virtio -smbios type=1,product=NixOS-EFI-Builder";
  preVM = ''
    truncate -s 6G guest.raw
    tar -cf xchg/store.tar -T ${closure}/store-paths
  '';
  postVM = ''
    cp ${firmware}/OVMF_VARS.fd vars.fd
    chmod u+w vars.fd
    ${pkgs.bash}/bin/bash ${./grub-efi-run.sh} ${pkgs.qemu}/bin/qemu-system-x86_64 ${firmware}/OVMF_CODE.fd
    touch "$out"
  '';
} ''
  # This builder runs only in the provisioning VM, with a blank virtio disk.
  test -f /tmp/xchg/store.tar
  test "$(cat /sys/class/dmi/id/product_name)" = NixOS-EFI-Builder
  test "$(blockdev --getsize64 /dev/vda)" = 6442450944
  test ! -e /dev/vda1
  ${pkgs.kmod}/bin/modprobe btrfs
  sfdisk /dev/vda <<EOF
  label: gpt
  size=512MiB, type=U
  type=L
  EOF
  mkfs.fat -F 32 /dev/vda1
  mkfs.btrfs /dev/vda2
  mkdir /mnt
  mount -t btrfs /dev/vda2 /mnt
  btrfs subvolume create /mnt/@
  btrfs subvolume create /mnt/@nix
  umount /mnt
  mount -t btrfs -o subvol=@ /dev/vda2 /mnt
  mkdir -p /mnt/{nix,boot,fixture}
  mount -t btrfs -o subvol=@nix /dev/vda2 /mnt/nix
  mount -t vfat /dev/vda1 /mnt/boot
  tar -xf /tmp/xchg/store.tar -C /mnt
  cp ${closure}/registration /mnt/fixture/registration
  cp ${./grub-efi-guest.sh} /mnt/fixture/check
  ln -s ${first.toplevel} /mnt/fixture/g1
  ln -s ${second.toplevel} /mnt/fixture/g2
  ln -s ${first.installBootLoader} /mnt/fixture/install1
  ln -s ${second.installBootLoader} /mnt/fixture/install2

  cd /mnt/boot
  mkdir -p EFI/{BOOT,systemd,nixos} loader/entries
  cp ${pkgs.systemd}/lib/systemd/boot/efi/systemd-bootx64.efi EFI/systemd/
  cp EFI/systemd/systemd-bootx64.efi EFI/BOOT/BOOTX64.EFI
  cp ${first.toplevel}/kernel EFI/nixos/linux.efi
  cp ${first.toplevel}/initrd EFI/nixos/initrd
  printf 'default original.conf\ntimeout 0\n' > loader/loader.conf
  cat > loader/entries/original.conf <<EOF
  title Original NixOS
  linux /EFI/nixos/linux.efi
  initrd /EFI/nixos/initrd
  options init=${first.toplevel}/init $(cat ${first.toplevel}/kernel-params) fixture.original=1
  EOF
  sha256sum EFI/*/* loader/loader.conf loader/entries/original.conf > /mnt/fixture/original.sha256
  cd /
  umount /mnt/boot /mnt/nix /mnt
'')
