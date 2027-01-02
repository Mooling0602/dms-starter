# Laptop GRUB trial and recovery plan

[简体中文](GRUB.zh.md) | [Boot selection](boot.nix) | [Test commands](../../MAINTENANCE.md#laptop-bootloader-migration-and-grub-profile-menu)

Use two independent UEFI entries on the same ESP. The firmware launches GRUB directly, or Linux Boot Manager for the existing systemd-boot menu. Neither menu starts the other. Keep Secure Boot disabled and leave firmware settings other than the approved boot entry and boot order, partitioning, external disks and the data migration rescue setup alone. This plan does not authorize creating roots, writing the ESP or NVRAM, changing the system profile or restarting.

## Inspection on 2027-01-02, revision `020233b`

| Check | Result |
| --- | --- |
| Firmware | Secure Boot disabled. Current and first entry `0001` is Linux Boot Manager, systemd-boot 262.2. No GRUB entry, pending `BootNext` or loader default override. Never assume these numbers are stable. |
| System | Generation 94, Noctalia Intel, Store prefix `vpam662w`. Booted system, running system, profile and selected default entry agree. The menu timeout is five seconds. |
| Internal disk | `/boot` is the 1 GiB FAT ESP on `nvme0n1p1`. Btrfs on `nvme0n1p3` supplies `/@`, `/@nix` and `/@data` for `/`, `/nix` and `/data`. Reidentify partitions by PARTUUID before any recovery. |
| Menu | Generations 87 through 94 have 20 on-disk NixOS entries with matching system targets. One additional rescue entry uses a separate closure. Four loader-only records and the firmware action are not additional on-disk systems. Choose recovery by verified layout and closure, not a generation cutoff. |
| Candidate | Evaluation only, not a built or installed laptop. EFI GRUB 2.14, `nodev`, `copyKernels = true`, limit 10, no OS probing, no removable install or NVRAM writes. No existing GRUB directory or vendor image was found. |
| Space | 1,010,556,928 bytes free (963.74 MiB). All 20 targets and four evaluated candidates share one Linux 7.4 kernel and initrd. The existing ESP copies match the Store contents. GRUB needs its own copy of the pair, 60,357,997 bytes (57.56 MiB), not 24 copies. |
| Recovery | No independent pin for generation 94 was found. The separate rescue root is not a pin for 94. Both rely on the same ESP kernel and initrd. Weekly GC uses `--delete-older-than 1d`. A stale menu can outlive the system it references. |

## 1. Repeat the read-only checks

```sh
bootctl --no-pager status
bootctl --no-pager list --json=short
findmnt -no SOURCE,FSTYPE,FSROOT,OPTIONS -M /boot
findmnt -no SOURCE,FSTYPE,FSROOT -M /
findmnt -no SOURCE,FSTYPE,FSROOT -M /nix
findmnt -no SOURCE,FSTYPE,FSROOT -M /data
lsblk -o NAME,SIZE,PARTTYPE,PARTUUID,FSTYPE,MOUNTPOINTS /dev/nvme0n1
df -B1 /boot
readlink /nix/var/nix/profiles/system
realpath -e /run/booted-system /run/current-system /nix/var/nix/profiles/system
ls -la /nix/var/nix/gcroots /nix/var/nix/gcroots/auto
systemctl --no-pager list-timers nix-gc.timer
```

Compare the entire boot order and pending overrides with a fresh read-only firmware listing. Check the default entry's `init=`, kernel and every initrd against the actual closure and files on the ESP. Only count entries backed by files. Inspect root links and their resolved targets directly. A directory listing alone is not proof of protection. Nix 2.35.6 can prune stale automatic links even during `nix-store -q --roots`; do not use it for a strictly read-only audit.

Stop on a missing or read-only ESP, changed disk identity, unexpected overrides, a missing recovery dependency, a running GC or a conflicting deployment. Recalculate from all distinct kernel and initrd Store paths, including history, other profiles and additional initrds. For this initial install require at least the rounded payload plus 64 MiB for GRUB, FAT overhead and temporary files, plus 256 MiB free after installation: 378 MiB today. This is a local safety margin, not an installer guarantee. Recheck actual free space afterwards. Never make room by deleting old boot files.

Inspect `/boot/grub`, `/boot/kernels`, `/boot/theme`, `/boot/converted-font.pf2`, `/boot/background.*` and `/boot/EFI/NixOS-boot` for collisions. Stop if any already exist on first installation. The [native installer](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1/nixos/modules/system/boot/loader/grub/install-grub.pl#L666-L675) removes unreferenced files from `kernels`. A separate EFI vendor directory does not isolate all installer writes.

## 2. Conditions before any host installation

1. **Confirm the fallback.** [The existing EFI test](../../tests/grub-efi-guest.sh) separately registers GRUB in OVMF, boots both generations, selects the original loader once and returns to GRUB. It does not prove the laptop firmware exposes both entries or test the laptop's Linux 7.4 and graphics drivers. Before installation, confirm the user can open the firmware boot menu and identify Linux Boot Manager. Stop if that route is unavailable.
2. **Protect the known good system, with separate approval.** Resolve the verified default's system directory to its exact `/nix/store` path. Create a new root-owned direct symlink such as `/nix/var/nix/gcroots/laptop-systemd-boot-recovery` to that directory, never to a profile link or `/run` path. Refuse an existing destination. Verify the literal link, final path, executable `init` and required closure paths. Keep it across updates and GC until explicitly retired. Never repurpose the data rescue root. A root does not preserve menu files or generation numbers.
3. **Prepare recovery, with separate approval.** Record firmware state, PARTUUIDs, menu IDs, closure paths and a checked private backup of the old EFI binaries, both fallback binaries, loader configuration, all entry files and their payloads outside the ESP. Include the rescue dependencies. Do not publish keys, random seeds or machine identifiers. Verify an independent UEFI recovery environment and the ability to reach the old menu before proceeding. A backup on the same disk is not disk failure protection.
4. **Review a build before installation.** In a separately approved change, set only `my.bootloader = "grub";` in [boot.nix](boot.nix). Build the exact laptop toplevel without activation. Record its resolved base and three child paths, compare the actual kernel and initrd set against the budget, and inspect the generated installer and XML. Require `NixOS-boot`, `--no-nvram`, no `--removable`, no unrelated changes and the expected four targets. No candidate generation number is reserved.

## 3. Trial, only after approval

Use a separately authorized boot-only rebuild of the reviewed revision (`nixos-rebuild boot --flake .#mooling-laptop` from the repository root), not a live switch. It changes the system profile and writes boot files. The running system may still be the old system. Do not reboot automatically. If the command fails, assume a partial update even if a native menu remains.

Check the active profile against the reviewed build. Verify the old files against the backup, unchanged firmware entries and order, the original default, the new `EFI/NixOS-boot/grubx64.efi`, `grub/grub.cfg`, `grub/grubenv` and `kernels` under the ESP. Use the pinned `grub-script-check` and `grub-editenv ... list`. Reject an unexpected `next_entry`, missing payload, mismatched `init=`, missing native or historical recovery, or less than 256 MiB free. The GRUB installer does not create a firmware entry or systemd-boot shortcut.

**Separate registration from file installation.** After the checks pass and the user approves the NVRAM change, inspect `efibootmgr -v` again. Match by ESP PARTUUID and EFI path, not label alone. Reuse a correct active entry. Stop on a conflicting or ambiguous entry. Only if absent, register GRUB once using the verified disk and ESP number. The example below assumes the inspected layout and puts GRUB first. This is a future privileged write, not a check:

```sh
efibootmgr --create --disk /dev/nvme0n1 --part 1 --label 'NixOS GRUB' --loader '\EFI\NixOS-boot\grubx64.efi'
```

`--create` normally prepends a new entry to `BootOrder`. Verify with `efibootmgr -v` that exactly one GRUB entry points to the correct ESP and path, Linux Boot Manager still targets `\EFI\systemd\systemd-bootx64.efi`, and the old entries retain their relative order. Do not assume a new ID or confuse `BootCurrent` with the next boot. Stop on any mismatch. Do not modify `loader.conf`, add a cross-menu entry or replace `BOOTX64.EFI`. Routine GRUB rebuilds retain `--no-nvram` and need no repeated registration.

The user controls the reboot. Confirm the firmware lists both loaders. In GRUB, select Noctalia and Intel explicitly for the first trial. An empty environment defaults to NVIDIA. If GRUB is missing or fails, select Linux Boot Manager in the firmware boot menu. To keep using systemd-boot, put Linux Boot Manager first in BIOS/UEFI setup and save. A temporary boot menu selection alone need not change the order.

## 4. Acceptance and recovery

- Match `BootCurrent` to the GRUB firmware entry and both `/run/booted-system` and `/run/current-system` to each recorded target. Check the three Btrfs mounts, ESP, greeter, compositor GPU, session and per-desktop preference for all four targets. Test native recovery and a compatible older system. Select Linux Boot Manager once from firmware and verify the pinned Intel system. If GRUB is first, confirm the next ordinary boot returns to GRUB. Check rescue dependencies without starting the rescue workflow.
- If preferences cannot be written, do not rely on `next_entry` clearing. Bypass GRUB via Linux Boot Manager and inspect ESP health and the environment block. If graphics fails, use the old Intel entry. Changing firmware order does not roll back the system profile, repository or user data.
- If installation or verification fails while Linux is running, stay in that session. Compare the profile and ESP with the saved state. Restore only verified damaged files with separate approval. If neither menu works, use the verified UEFI recovery environment, identify the internal disk by recorded IDs, inspect `@`, `@nix` and the ESP read-only first, and check the pinned closure. Never format, repartition or overwrite the entire ESP. Stop for a reviewed repair plan if a dependency is missing.
- For a permanent rollback, separately review restoring the old selector and system profile. Recheck the pinned closure, rescue payloads and old default before any boot-only rebuild. The [systemd-boot builder](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1/nixos/modules/system/boot/loader/systemd-boot/systemd-boot-builder.py#L625-L638) can delete stale entries and shared payloads. The laptop's systemd-boot configuration permits EFI variable writes. Do not run it as an automatic no-firmware rollback.
- Keep both firmware entries and the recovery pin after acceptance. Recheck both loaders, their paths and `BootOrder` after a generation update. If firmware drops an entry, inspect the files and request a separate registration decision rather than creating duplicates or replacing the fallback file.
