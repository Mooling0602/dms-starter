{ lib, noDisplay, specialArgs, ... }:

let
  optionalImports = import ../../../utils/optional_import.nix;
in
{
  imports = optionalImports [ ../../../apps/nvchad/default.nix ] ++ (if noDisplay then [ ] else optionalImports ([
    ../../optional/screen-recorder.nix
    ../../optional/kde-connect.nix
  ] ++ lib.optional (specialArgs ? codex-desktop) ../../../apps/codex-desktop/default.nix ++ [
    ../../../apps/ely-office/default.nix
    ../../../apps/wps-office.nix
    ../../../apps/krecorder.nix
    ../../../apps/element-desktop.nix
    ../../../apps/google-chrome.nix
    ../../../apps/opencode-desktop.nix
    ../../../apps/qq/default.nix
    ../../../apps/wechat.nix
  ]));
}
