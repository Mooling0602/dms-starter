# Noctalia shell

This layer provides Noctalia v5 with selectable compositors and login managers.

It supports:

- Compositors: `umbriel` (default) and `niri`.
- Login managers: `noctalia-greeter` (default) and `dux-greeter`.

Both compositors consume `provide.my.displayBindings`. The host maps logical monitor names to physical outputs, exact modes, VRR capability, scale, and rotation; the compositor layer generates its own output configuration file.

Host-specific settings live under `hosts/<host>/desktop/noctalia/`. Shared desktop configuration and theme handling live in `shell.nix` and `theme-auto.nix`. Configuration read by Noctalia is layered so GUI-managed state under `~/.local/state/noctalia/settings.toml` can override declared defaults. `zed.nix` selects the Noctalia Light and Noctalia Dark themes rendered by the community `zed` template and merges them into Zed settings supplied by `modules/home/defaults/ide.nix`.

See [../../../CONTEXT.md](../../../CONTEXT.md) for behavior and [../../../MAINTENANCE.md](../../../MAINTENANCE.md) for upstream workarounds.

[简体中文](README.zh.md)
