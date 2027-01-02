{
  config,
  inputs,
  lib,
  ...
}:

# System module for the DMS desktop layer.

let
  # This implementation's desktop name, derived from this file's own directory
  # (modules/desktop/<name>/). Not hardcoded, so the assertion follows a rename
  # instead of drifting from the directory name. Bare baseNameOf is used because
  # it is in the Nix prelude (equivalent to builtins.baseNameOf).
  desktopName = baseNameOf ./.;
in
{
  imports = [
    ./compositor/niri/system.nix
    ./login-manager/dux-greeter/default.nix
  ];

  # Used by the fallback assertion in definition/default.nix: only set when
  # this module is present. Stays false when the desktop layer is imported but
  # the implementation is missing from `imports`, and that side reports it.
  provide.my.desktopImplementationLoaded = true;
  provide.my.compositorCandidates = [ "niri" ];
  provide.my.loginManagerCandidates = [ "dux-greeter" ];
  my.defaultCompositor = lib.mkDefault "niri";
  my.loginManager = lib.mkDefault "dux-greeter";

  # This module asserts that it is the desktop declared by my.desktopLayer. Placing
  # it in the implementation rather than in hosts/<host>/desktop/<name>/ means
  # only the implementation knows generically which desktop is actually loaded,
  # so the half-wrong case (declared A but imported B) is caught on any host,
  # not just the missing-import case.
  assertions = [
    {
      assertion = config.my.desktopLayer == desktopName;
      message = ''
        桌面模块不一致：my.desktopLayer 声明的是 "${config.my.desktopLayer}"，
        但实际加载的桌面实现是 "${desktopName}"。

        当前加载的是 modules/desktop/${desktopName}/system.nix。
        请检查主机的 `my.desktop` 声明、桌面特化与实现映射，以及是否存在额外导入。
      '';
    }
  ];

  # This desktop's own Home Manager modules are mounted here, so dms-shell,
  # dsearch and dank-calendar enter the user environment only when DMS
  # is selected. Desktop-independent HM config stays in modules/home/ and is
  # imported unconditionally by modules/core.nix.
  # These used to be hardcoded in flake.nix's home-manager.users.<name>.imports,
  # so they stayed active after switching to kde-plasma (leftover dms.service,
  # dsearch.service, ...).
  home-manager.sharedModules = [
    ./default.nix
    inputs.dms.homeModules.dank-material-shell
    inputs.danksearch.homeModules.dsearch
    inputs.dankcalendar.homeModules.dank-calendar
  ];

  # DMS uses a dedicated PAM service for the lock screen. Follow the howdy
  # module instead of forcing face auth on: with `services.howdy` disabled the
  # lock screen keeps its plain password stack (pam_unix + pam_deny).
  # Keep this assignment unconditional: it is the only thing that registers
  # /etc/pam.d/dankshell, and DMS only falls back to its own
  # ~/.local/state/pam/dankshell when that file is absent (#2789).
  security.pam.services.dankshell.howdy.enable = config.services.howdy.enable;

  # gpu-screen-recorder's KMS capture escalates via pkexec
  # (org.freedesktop.policykit.exec), which normally prompts for a password on
  # every recording. Allow wheel-group members in local sessions to run it
  # without a password. The program match uses the nix store path fragment
  # "-gpu-screen-recorder-" to avoid version drift. Having the rule when
  # gpu-screen-recorder is not active in the current environment should be
  # harmless.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.policykit.exec" &&
            subject.isInGroup("wheel") && subject.local) {
            var program = action.lookup("program");
            if (program && program.indexOf("-gpu-screen-recorder-") !== -1) {
                return polkit.Result.YES;
            }
        }
    });
  '';
}
