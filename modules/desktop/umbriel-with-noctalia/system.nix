{
  config,
  pkgs,
  ...
}:

# system module for the setup of desktop module umbriel-with-noctalia
#
# Umbriel is the Noctalia team's wlroots compositor. This layer keeps the
# Noctalia shell and the theming stack of noctalia-with-niri and replaces the
# compositor: no niri unit, no NIRI_CONFIG drop-in and no custom.kdl overlay.
# Both layers stay independent so a host selects exactly one through its
# `desktop` let binding, and the niri layer keeps working unchanged.

let
  # This implementation's desktop name, derived from this file's own directory
  # (modules/desktop/<name>/). See the sibling layer for the full rationale.
  desktopName = baseNameOf ./.;

  # wlroots 0.20.2 only blits multi-GPU buffers when the scanout GPU can
  # import them. NVIDIA cannot import Intel buffers in either direction on
  # this laptop, so the local patch adds an opt-in CPU copy fallback. The
  # environment switch is set by the host layer; without it Umbriel keeps
  # rendering on the Intel GPU and the patch is inert.
  wlrootsCpuCopy = pkgs.wlroots_0_20.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ../../../patches/wlroots-0.20-mgpu-cpu-copy.patch
    ];
  });

  umbrielCpuCopy = pkgs.umbriel.override {
    wlroots_0_20 = wlrootsCpuCopy;
  };

  # Check the TOML with the exact compositor binary this layer installs, the
  # same way the niri layer runs `niri validate` at build time. The host file is
  # staged as the default so a relative include never goes missing; the palette
  # is deliberately absent, because noctalia.toml is optional and its template
  # placeholders are not colors until the shell renders them.
  umbrielConfigFile = pkgs.runCommand "umbriel-config.toml" {
    nativeBuildInputs = [ umbrielCpuCopy ];
  } ''
    mkdir check
    cp ${./umbriel-config.toml} check/config.toml
    cp ${./umbriel-host-default.toml} check/host.toml
    umbriel config validate -c "$(pwd)/check/config.toml"
    cp ${./umbriel-config.toml} $out
  '';
in
{
  imports = [
    # Login screen. noctalia-greeter runs on greetd with its own wlroots
    # compositor, so it does not need the nested niri session the sibling layer
    # uses for dux-greeter.
    ./greeter.nix
  ];

  # Used by the fallback assertion in modules/system/config.nix.
  my.desktopImplementationLoaded = true;

  assertions = [
    {
      assertion = config.my.desktop == desktopName;
      message = ''
        桌面模块不一致：my.desktop 声明的是 "${config.my.desktop}"，
        但实际加载的桌面实现是 "${desktopName}"。

        当前加载的是 modules/desktop/${desktopName}/system.nix。
        通常意味着 hosts/<host>/default.nix 顶部的 `desktop` let 绑定与
        hosts/<host>/desktop/${config.my.desktop}/default.nix 里 import 的实现
        不是同一个：前者决定 my.desktop，后者决定实际加载哪个实现。
      '';
    }
  ];

  # This desktop's own Home Manager modules enter the user environment only
  # when umbriel-with-noctalia is selected.
  home-manager.sharedModules = [ ./default.nix ];

  # Hand the checked file to the Home Manager module instead of its source path.
  home-manager.extraSpecialArgs.umbrielConfigFile = umbrielConfigFile;

  # The nixpkgs module (programs.wayland.umbriel) installs pkgs.umbriel,
  # registers the display-manager session, installs the matching
  # xdg-desktop-portal-umbriel and brings up the umbriel.service unit
  # (Type=notify), which is what queues graphical-session.target for
  # noctalia.service. Using the nixpkgs package keeps the closure on one
  # nixpkgs and on cache.nixos.org, without the project's Cachix cache.
  programs.umbriel.enable = true;
  programs.umbriel.package = umbrielCpuCopy;

  # Noctalia plays freedesktop notification sounds through the sound theme.
  # The shell itself is installed and supervised by the Home Manager layer
  # instead of by both modules at once, same as in noctalia-with-niri.
  xdg.sounds.enable = true;

  # The lock screen unlocks through the PAM service "login", so no dedicated
  # service is declared here. Privileged prompts are answered by Noctalia's own
  # polkit agent, enabled in default.nix.

  # gpu-screen-recorder's KMS capture escalates via pkexec, which normally
  # prompts for a password on every recording. Allow wheel-group members in
  # local sessions to run it without a password. Same rule as the sibling
  # layers: only one desktop implementation is imported per host, so the copies
  # never load together, and the rule disappears with this desktop.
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
