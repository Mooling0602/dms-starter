{ config, lib, ... }:

# system module for the setup of desktop module kde-plasma

let
  optionalImports = import ../../../utils/optional_import.nix;

  # This implementation's desktop name, derived from this file's own directory
  # (modules/desktop/<name>/). Not hardcoded, so the assertion follows a rename
  # instead of drifting from the directory name. Bare baseNameOf is used because
  # it is in the Nix prelude (equivalent to builtins.baseNameOf).
  desktopName = baseNameOf ./.;
in
{
  imports = [
    ./compositor/kwin/system.nix
    ./login-manager/plasma-login-manager/default.nix
  ] ++ optionalImports [ ./keyring.nix ];

  # Used by the fallback assertion in definition/default.nix: only set when
  # this module is present. Stays false when the desktop layer is imported but
  # the implementation is missing from `imports`, and that side reports it.
  provide.my.desktopImplementationLoaded = true;
  provide.my.compositorCandidates = [ "kwin" ];
  provide.my.loginManagerCandidates = [ "plasma-login-manager" ];
  my.compositor = lib.mkDefault "kwin";
  my.loginManager = lib.mkDefault "plasma-login-manager";

  # This module asserts that it is the desktop declared by my.desktopLayer. The two
  # sides come from independent sources: my.desktopLayer is the let binding written
  # by hand at the top of hosts/<host>/default.nix, desktopName is this file's
  # own directory name. The half-wrong case (declared A, loaded B) is therefore
  # caught at evaluation time (this did happen on kde-plasma).
  assertions = [
    {
      assertion = config.my.desktopLayer == desktopName;
      message = ''
        桌面模块不一致：my.desktopLayer 声明的是 "${config.my.desktopLayer}"，
        但实际加载的桌面实现是 "${desktopName}"。

        当前加载的是 modules/desktop/${desktopName}/system.nix。
        请检查主机的 `desktop` let 绑定与桌面实现映射，以及是否存在额外导入。
      '';
    }
  ];
}
