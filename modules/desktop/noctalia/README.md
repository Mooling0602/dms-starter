# Noctalia shell

This layer provides Noctalia v5 with selectable compositors and login managers.

It supports:

- Compositors: `umbriel` (default) and `niri`.
- Login managers: `noctalia-greeter` (default) and `dux-greeter`.

The laptop enables both sessions with the following host settings. To offer just Niri, set both the default and the list to Niri. Changing the default alone does not remove the other session from an explicit list.

```nix
my.defaultCompositor = "umbriel";
my.compositors = [ "umbriel" "niri" ];
```

Choose the GPU at boot. At Noctalia Greeter, press F3 to choose the compositor. Log out before changing sessions. Both use one Noctalia service and separate configuration files at `~/.config/umbriel/config.toml` and `~/.config/niri/config.kdl`. The running compositor selects the portal backends, not the default session. Dux can run on Niri without offering it as a user session.

`nix build --offline --no-link --impure --file tests/noctalia-sessions.nix` from the repository root checks the two laptop configurations, palettes, portal files and greeter discovery with Nixpkgs Niri. It does not test the laptop's development build or an interactive login. After deployment, test Umbriel, Niri and Umbriel again without rebooting. Check `echo "$XDG_CURRENT_DESKTOP"`, `systemctl --user is-active noctalia niri umbriel`, screen sharing and input capture on each login. Only Noctalia and the chosen compositor should be active among those three units.

Both compositors consume `provide.my.displayBindings`. The host maps logical monitor names to physical outputs, exact modes, VRR capability, scale, and rotation; the compositor layer generates its own output configuration file.

Host-specific settings live under `hosts/<host>/desktop/noctalia/`. Shared desktop configuration and theme handling live in `shell.nix` and `theme-auto.nix`. Configuration read by Noctalia is layered so GUI-managed state under `~/.local/state/noctalia/settings.toml` can override declared defaults. `zed.nix` selects the Noctalia Light and Noctalia Dark themes rendered by the community `zed` template and merges them into Zed settings supplied by `modules/home/defaults/ide.nix`.

See [../../../CONTEXT.md](../../../CONTEXT.md) for behavior and [../../../MAINTENANCE.md](../../../MAINTENANCE.md) for upstream workarounds.

[简体中文](README.zh.md)
