# Desktop layer

This directory provides desktop implementations. Each desktop layer owns its login-manager and compositor sublayers.

Register each system entry point in `implementations.nix`. Hosts select the implementation statically and may also provide a separate host-specific desktop extension.

A login manager can present multiple compositor sessions, but the combinations have not been thoroughly evaluated. The current recommendation is to use one login manager and one compositor for a given desktop layer.

See [../../ARCHITECTURE.md](../../ARCHITECTURE.md) for layer boundaries and [../../CONTEXT.md](../../CONTEXT.md) for current implementations.

[简体中文](README.zh.md)
