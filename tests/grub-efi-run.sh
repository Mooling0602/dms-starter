#!/usr/bin/env bash
set -euo pipefail
qemu=$1
firmware=$2

boot() {
    local step=$1
    echo "Starting EFI boot: $step"
    if ! timeout 100 "$qemu" -machine q35,accel=kvm -cpu host -smp 2 -m 2048 \
        -nic none -display none -serial stdio -monitor none -no-reboot \
        -smbios "type=1,product=NixOS-EFI-Fixture,serial=$step" -device virtio-rng-pci \
        -drive "if=pflash,format=raw,readonly=on,file=$firmware" \
        -drive if=pflash,format=raw,file=vars.fd \
        -drive if=virtio,format=raw,file=guest.raw > serial.log 2>&1 ||
        ! grep -q "^EFI-PASS $step" serial.log; then
        tail -c 4000 serial.log >&2
        exit 1
    fi
    grep '^EFI-' serial.log
}

for step in original default upgrade inherited once intel nvidia native history restored fallback return; do
    boot "$step"
done
