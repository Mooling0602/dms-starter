# TODO

[简体中文](TODO.zh.md)

## Compositor GPU selection

The current laptop configuration covers Noctalia and DMS. Revisit this when adding a desktop or compositor that needs a new GPU combination.

- [ ] Replace the [laptop desktop allowlist](hosts/mooling-laptop/desktop/variants.nix#L4-L7) with GPU choices derived from the enabled compositors. Each compositor should declare which GPUs it can render on and how to select one. The host supplies the available devices and their preferred order. Desktop environments should not need GPU declarations.
- [ ] Decide which GPU choices to offer when login sessions support different GPUs. A possible default is to offer only GPUs supported by every enabled session, since the user chooses a GPU at boot and a session at login.

**Acceptance check:** A new desktop using an existing compositor gets the appropriate boot targets and per-desktop GPU preferences without changes to the laptop allowlist or GRUB generator. Verify that the existing Noctalia and DMS choices still work.
