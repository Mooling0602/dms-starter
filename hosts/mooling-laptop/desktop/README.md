# Host-specific desktop configuration

Edit [default.nix](default.nix) to select the base desktop and the desktop modules to build:

```nix
my.desktop = "noctalia";
my.enabledDesktopLists = [ "noctalia" "dms" ];
```

`my.multipleDesktops` defaults to `true`. The list must contain the base and at least one other supported desktop, without duplicates. Reordering it never changes the base. [variants.nix](variants.nix) adds the GPU choices. A child that changes desktops replaces both the inherited implementation and its host extension.

For one desktop, add `my.multipleDesktops = false;` in the same declaration. Keep the list for later or remove it. With Noctalia this builds only `noctalia-intel` and `noctalia-nvidia`, both with Umbriel and Niri via F3. With `my.desktop = "dms";` it builds only `dms-intel` and `dms-nvidia`, both with Niri. Login sessions never add boot entries.

The default configuration builds four targets per generation. Choose the desktop and render GPU at boot, then choose the session at login. NVIDIA PRIME application offload remains available in both modes.

| Entry | Desktop | Renderer | Login |
| --- | --- | --- | --- |
| `noctalia-intel` (base) | Noctalia | Intel | Noctalia Greeter: Umbriel (default) or Niri via F3 |
| `noctalia-nvidia` | Noctalia | NVIDIA | Noctalia Greeter: Umbriel (default) or Niri via F3 |
| `dms-intel` | DMS | Intel | Dux Greeter: Niri |
| `dms-nvidia` | DMS | NVIDIA | Dux Greeter: Niri |

The systemd-boot fallback lists four entries for generation 94. Look for `noctalia-intel` in the system label after the generation number. It identifies the base system, not a fourth specialisation. The other three names appear before the generation number. Generation 93 still uses the untagged base and `nvidia-compositor` for Noctalia.

The configured GRUB menu starts with Noctalia and DankMaterialShell. Each opens a GPU list with NVIDIA first, then Intel. With no saved choices the timeout selects Noctalia and NVIDIA, not the Intel base. Each desktop remembers its own GPU. Single desktop mode shows GPUs directly without changing the saved desktop. For example, after choosing DMS with Intel, temporarily using Noctalia alone does not replace the DMS preference.

Run `nix eval --offline --impure --json --file tests/laptop-desktops-eval.nix` from the repository root to check the mapping and desktop isolation. Select a tested fallback by its storage layout and available system closure, not by a generation cutoff. See the [GRUB trial and recovery plan](../GRUB.md).

[简体中文](README.zh.md)
