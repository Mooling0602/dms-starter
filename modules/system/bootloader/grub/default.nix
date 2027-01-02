{ config, lib, pkgs, ... }:

let
  grub = config.boot.loader.grub;
  profiles = config.provide.my.bootProfiles;
  manifest = pkgs.writeText "boot-profiles.json" (builtins.toJSON profiles);
  tools = if grub.efiSupport then pkgs.grub2_efi else pkgs.grub2;
in
{
  config = lib.mkIf (config.my.bootloader == "grub") (lib.mkMerge [
    {
      # Use the native per-ESP GRUB ID. Do not claim the removable path,
      # register a new firmware entry or reorder existing boot options.
      boot.loader.efi.canTouchEfiVariables = lib.mkIf grub.efiSupport false;
      boot.loader.grub = {
        enable = true;
        efiInstallAsRemovable = false;
        device = lib.mkIf grub.efiSupport (lib.mkDefault "nodev");
        copyKernels = lib.mkIf grub.efiSupport (lib.mkDefault true);
        configurationLimit = lib.mkIf grub.efiSupport (lib.mkDefault 10);
      };
    }
    (lib.mkIf (!config.isSpecialisation && profiles != [ ]) {
      boot.loader.grub = {
        # Keep NixOS in charge of the kernel, initrd, secrets and history.
        # Only the current generation is bracketed for the menu renderer.
        default = "0";
        extraEntriesBeforeNixOS = false;
        extraConfig = lib.mkAfter "# BEGIN current boot profiles";
        extraEntries = lib.mkBefore "# END current boot profiles";
        extraInstallCommands = lib.concatMapStrings (target: ''
          grubDir=${lib.escapeShellArg target.path}/grub
          if [ ! -e "$grubDir/grubenv" ]; then
            ${tools}/bin/grub-editenv "$grubDir/grubenv" create || echo 'Boot preferences unavailable' >&2
          fi
          ${pkgs.python3}/bin/python ${./menu.py} ${manifest} "$1" "$grubDir/grub.cfg" ${tools}/bin/grub-script-check
        '') grub.mirroredBoots;
      };
    })
  ]);
}
