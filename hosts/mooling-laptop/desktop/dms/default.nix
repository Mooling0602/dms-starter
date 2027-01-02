{ config, lib, ... }:

{
  home-manager.sharedModules = [
    { programs.dank-material-shell.settings.updaterUpgradeInWindow = true; }
  ] ++ lib.optionals (builtins.elem "niri" config.my.compositors) [
    ({ laptopCompositorRenderDevice, ... }: {
      programs.niri.settings.debug.render-drm-device = laptopCompositorRenderDevice;
    })
  ];
}
