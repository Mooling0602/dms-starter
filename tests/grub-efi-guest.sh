#!/usr/bin/env bash
# Only invoked inside the disposable NixOS guest.
set -Eeuo pipefail
test -e /sys/firmware/efi
test -d /fixture
test "$(cat /sys/class/dmi/id/product_name)" = NixOS-EFI-Fixture
step=$(cat /sys/class/dmi/id/product_serial)
trap 'echo "EFI-FAIL $step at line $LINENO: $BASH_COMMAND"; systemctl --no-block poweroff' ERR
test "$(lsblk -dn -o PTTYPE /dev/vda)" = gpt
test "$(findmnt -nr -o FSTYPE,FSROOT -M /)" = 'btrfs /@'
test "$(findmnt -nr -o FSTYPE,FSROOT -M /nix)" = 'btrfs /@nix'
test "$(findmnt -nr -o FSTYPE,SOURCE -M /boot)" = 'vfat /dev/vda1'
echo "EFI-MOUNTS GPT /@ /@nix FAT32"
cd /boot
sha256sum --quiet -c /fixture/original.sha256
profile=/nix/var/nix/profiles/system
env=grub/grubenv
export NIX_REMOTE=local

expect() {
    local target=/fixture/g$1
    if [[ $2 != noctalia-intel ]]; then target+=/specialisation/$2; fi
    target=$(realpath -e "$target")
    test "$(realpath -e /run/booted-system)" = "$target"
    test "$(realpath -e /run/current-system)" = "$target"
    grep -Fw "fixture.generation=$1" /proc/cmdline >/dev/null
    grep -Fw "fixture.target=$2" /proc/cmdline >/dev/null
    echo "EFI-SYSTEM $step G$1 $2 $(uname -r) $target"
}

install_generation() {
    local system before
    system=$(realpath -e "/fixture/g$1")
    nix-env --profile "$profile" --set "$system"
    test "$(realpath -e "$profile-$1-link")" = "$system"
    before=$(efibootmgr -v)
    "/fixture/install$1" "$system"
    test "$(efibootmgr -v)" = "$before"
    sha256sum --quiet -c /fixture/original.sha256
    test -s EFI/NixOS-boot/grubx64.efi
    grub-script-check grub/grub.cfg
    grep -q -- '--id desktop-dms' grub/grub.cfg
    grep -q "NixOS - Configuration $1 " grub/grub.cfg
    echo "EFI-INSTALLED G$1, original files and firmware entries intact"
}

efibootmgr > /run/boot-entries
current=$(grep '^BootCurrent: ' /run/boot-entries)
current=${current#BootCurrent: }
[[ $current =~ ^[[:xdigit:]]{4}$ ]]
if [[ $step == original || $step == fallback ]]; then
    grep -qw 'fixture.original=1' /proc/cmdline
    expect 1 noctalia-intel
else
    if grep -qw 'fixture.original=1' /proc/cmdline; then false; fi
    test -s "$env"
    grep -Fq "Boot$current* FixtureGRUB" /run/boot-entries
    prefs=$(grub-editenv "$env" list)
    if grep -q '^next_entry=.' <<< "$prefs"; then false; fi
fi

case "$step" in
    original)
        nix-store --load-db < /fixture/registration
        printf '%s\n' "$current" > /fixture/original-boot
        install_generation 1
        # Only the test fixture selects an EFI entry, in disposable OVMF variables.
        efibootmgr -c -d /dev/vda -p 1 -L FixtureGRUB -l '\EFI\NixOS-boot\grubx64.efi'
        ;;
    default)
        expect 1 noctalia-nvidia
        grep -Fxq 'last_desktop=noctalia' <<< "$prefs"
        grep -Fxq 'last_gpu_noctalia=NVIDIA' <<< "$prefs"
        grub-editenv "$env" set last_desktop=dms last_gpu_dms=Intel
        ;;
    upgrade)
        expect 1 dms-intel
        sha256sum "$env" > /fixture/prefs.sha256
        install_generation 2
        sha256sum --quiet -c /fixture/prefs.sha256
        grep -q 'NixOS - Configuration 1 ' grub/grub.cfg
        ;;
    inherited)
        expect 2 dms-intel
        grub-editenv "$env" set 'next_entry=desktop-dms>gpu-NVIDIA'
        ;;
    once)
        expect 2 dms-nvidia
        grub-editenv "$env" set 'next_entry=desktop-noctalia>gpu-Intel'
        ;;
    intel)
        expect 2 noctalia-intel
        grub-editenv "$env" set 'next_entry=desktop-noctalia>gpu-NVIDIA'
        ;;
    nvidia)
        expect 2 noctalia-nvidia
        grub-editenv "$env" set 'next_entry=native-nixos>0'
        ;;
    native)
        expect 2 noctalia-intel
        grub-editenv "$env" set 'next_entry=NixOS - All configurations>1>0'
        ;;
    history)
        expect 1 noctalia-intel
        test "$(realpath -e "$profile")" = "$(realpath -e /fixture/g2)"
        ;;
    restored)
        expect 2 dms-intel
        efibootmgr -n "$(cat /fixture/original-boot)"
        ;;
    fallback)
        test "$current" = "$(cat /fixture/original-boot)"
        test -s EFI/NixOS-boot/grubx64.efi
        ;;
    return) expect 2 dms-intel ;;
    *) false ;;
esac
if [[ $step != original && $step != default && $step != fallback ]]; then
    grep -Fxq 'last_desktop=dms' <<< "$prefs"
    grep -Fxq 'last_gpu_dms=Intel' <<< "$prefs"
    grep -Fxq 'last_gpu_noctalia=NVIDIA' <<< "$prefs"
fi
echo "EFI-PASS $step"
systemctl --no-block poweroff
