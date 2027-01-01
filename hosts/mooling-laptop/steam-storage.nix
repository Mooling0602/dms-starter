{ config, lib, pkgs, ... }:

# Host-specific storage wrapper around the Steam package selected by
# modules/optional/gaming.nix. The mkForce below intentionally replaces that
# package with a wrapper that verifies /data before Steam starts.

let
  steamRoot = "/data/Games/SteamClient";
  stateRoot = "/data/Games/SteamState";
  dataUuid = lib.removePrefix "/dev/disk/by-uuid/" config.fileSystems."/data".device;
  links = {
    ".local/share/Steam" = steamRoot;
    ".steam" = "${stateRoot}/steam";
    ".config/millennium" = "${stateRoot}/millennium-config";
    ".local/share/millennium" = "${stateRoot}/millennium-data";
  };
  mountCheck = ''
    if [ "$(${pkgs.util-linux}/bin/findmnt -rn -o UUID,FSROOT --mountpoint /data)" != ${lib.escapeShellArg "${dataUuid} /@data"} ]; then
      echo "Steam storage: /data is not mounted from the expected @data subvolume" >&2
      exit 1
    fi
  '';
  checkLinks = lib.concatStringsSep "\n" (lib.mapAttrsToList (name: target: ''
    if [ "$(${pkgs.coreutils}/bin/readlink -f "$HOME/${name}")" != ${lib.escapeShellArg target} ]; then
      echo "Steam storage: $HOME/${name} does not point to ${target}" >&2
      exit 1
    fi
  '') links);
  steamStorageCheck = pkgs.writeShellScript "steam-storage-check" (mountCheck + checkLinks);
  guardedSteam = lib.makeOverridable (args: let
    steam = pkgs.steamWithMillennium.override args;
  in pkgs.symlinkJoin {
    name = "steam-with-millennium-guarded";
    paths = [ steam ];
    passthru = { inherit (steam) run; };
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/steam" --run '${steamStorageCheck} || exit 1'
    '';
  }) { };
in
{
  programs.steam.package = lib.mkForce guardedSteam;

  home-manager.users.${config.my.username} = { config, lib, ... }: {
    home.file = lib.mapAttrs (_: target: {
      source = config.lib.file.mkOutOfStoreSymlink target;
      force = true;
    }) links;

    home.activation.checkSteamStorage = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      ${mountCheck}
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: target: ''
        if [ ! -d ${lib.escapeShellArg target} ]; then
          echo "Steam storage: missing ${target}" >&2
          exit 1
        fi
        if [ -e "$HOME/${name}" ] || [ -L "$HOME/${name}" ]; then
          if [ ! -L "$HOME/${name}" ] || [ "$(${pkgs.coreutils}/bin/readlink -f "$HOME/${name}")" != ${lib.escapeShellArg target} ]; then
            echo "Steam storage: refusing to replace $HOME/${name}" >&2
            exit 1
          fi
        fi
      '') links)}
    '';
  };
}
