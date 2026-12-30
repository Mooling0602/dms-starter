{ lib, pkgs, ... }:

# WPS Office, Linux Personal edition.

let
  optionalImports = import ../utils/optional_import.nix;
in
{
  imports = optionalImports [ ../modules/optional/wps-update-dialog.nix ];

  home.packages = lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
    # WPS ships its own Qt 5.12 plus an fcitx5 input context plugin that Qt
    # never selects by itself, so CJK input needs QT_IM_MODULE here rather than
    # in the session, where the other Qt applications do not want it. Its UI
    # scale comes from Xft.dpi instead: that custom Qt has no QT_SCALE_FACTOR
    # support. Details in MAINTENANCE.md.
    (pkgs.wpsoffice-cn.overrideAttrs (old: {
      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.makeWrapper ];
      postFixup = (old.postFixup or "") + ''
        for prog in et wpp wps wpspdf; do
          wrapProgram "$out/bin/$prog" \
            --set QT_IM_MODULE fcitx
        done
      '';
    }))
  ];
}
