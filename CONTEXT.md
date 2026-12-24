# Project context

This file records the repository layout, current design decisions, and operational facts that coding agents need. Rules for agents live in [AGENTS.md](AGENTS.md). Target architectural boundaries live in [ARCHITECTURE.md](ARCHITECTURE.md), and temporary patches or upstream workarounds live in [MAINTENANCE.md](MAINTENANCE.md).

## Repository map

- `hosts/<hostname>/`: machine-specific configuration. The directory name is injected as `hostname` and must match `my.hostname`. Each host declares its owner in `my.username`, selects a static desktop binding in `let desktop`, and controls graphical modules with a static `let noDisplay` binding. Host-authored boot declarations, including the boot loader and host-specific kernel, driver, resume, and emulation settings, live in `hosts/<hostname>/boot.nix`, imported directly by the host.
- `inputs.nix`: top-level flake input declarations plus explicit imports of owner-local input fragments, imported by `flake.nix`.
- `definition/`: top-level definition layer. `definition/default.nix` declares the abstract options, defaults, assertions, and warnings; its offline option checks live under `definition/tests/`.
- `modules/system/`: system-wide modules shared by all users and desktops.
- `modules/home/`: desktop-independent Home Manager integration. `modules/home/defaults/` holds shared defaults, and `modules/home/<username>/` holds personal configuration.
- `modules/desktop/<desktop>/`: desktop layers. Each layer owns its `compositor/` and `login-manager/` sublayers.
- `modules/optional/`: composable feature modules. Their scope is determined by the importing host, desktop, or user layer.
- `apps/`: application configuration and packaging. Application modules are optional. Some modules are system modules and some are Home Manager modules, and input-only directories own flake input fragments for an application or application category.
- `assets/`: shared visual and personal resources. Shared Noctalia payloads are in `assets/noctalia/`, and user assets live under `assets/<username>/`.
- `scripts/`: operational scripts. External scripts used by optional modules belong under `scripts/optional/<module>/`.
- `overlays/`: Nixpkgs overlays shared by all hosts.
- `patches/`: source patches referenced by overlays or package overrides.
- `tests/`: offline evaluation checks for assembled configurations and cross-layer behavior.
- `user_profiles/`: runtime configuration snapshots kept for backup and review.
- `modules/core.nix`: global NixOS and Home Manager wiring. It is not a layer.

`flake.nix` imports its input declarations from `inputs.nix`, discovers host directories from `hosts/`, and injects `hostname` and `inputs` through `specialArgs`. It must not contain a concrete username or hostname.

Flake inputs remain static at the top level. Inputs owned by an application or desktop layer live in an `input.nix` attrset fragment beside that owner, for example `apps/<name>/input.nix` or `modules/desktop/dms/input.nix`. `inputs.nix` lists the fragment paths explicitly and merges them with `//`; there is no implicit discovery, and modules cannot add flake inputs on their own. NvChad keeps `nvcfg` and `nix4nvchad` together in `apps/nvchad/input.nix`. `dw-proton` lives in `apps/dw-proton/input.nix` because it is an application input, while `modules/optional/gaming.nix` consumes it. The DMS layer keeps `dms`, `dgop`, `danksearch`, and `dankcalendar` in `modules/desktop/dms/input.nix`; `dgop` is retained for the DMS desktop layer. `apps/deepseek-harness/input.nix` owns `deepseek-harness-linux`, whose `dsh` and `dsh-desktop` packages are exposed by `overlays/custom-packages.nix`. `apps/llm-agents/input.nix` owns the AI tool source `llm-agents`, which provides `pi` and `reasonix`; it belongs in the application layer even though it is a package source because it only serves AI tools. `apps/aagl/input.nix` owns `aagl`, whose anime game launcher overlay is included by `overlays/default.nix` and provides `sleepy-launcher` and related packages. `apps/zen-browser/input.nix` owns `zen-browser`, exposed by `overlays/custom-packages.nix`. Shared infrastructure (`nixpkgs` and `home-manager`), the shared compositor package source `niri`, and the general package source `nix-packages` remain in `inputs.nix`.

## Layering and Home Manager wiring

`definition/default.nix` defines public `my.*` options and internal `provide.my.*` flags. Full option definitions and validation rules are in [ARCHITECTURE.md](ARCHITECTURE.md).

Desktop implementations assert that `my.desktopLayer` matches their own directory name and set `provide.my.desktopImplementationLoaded`. Compositors and login managers are imported statically and enabled through conditional configuration. Module selection cannot read `config.my.*` while building `imports`; use `let` bindings in host files.

`modules/desktop/implementations.nix` maps desktop names to required system module entry points. Each graphical host selects one from its static `desktop` binding and independently imports `hosts/<host>/desktop/<desktop>/default.nix` only when present. That optional module contains host-specific additions, not the shared implementation. Headless hosts import neither.

Imports of modules under `modules/optional/` and `apps/` use the `optionalImports` helper from `utils/optional_import.nix`. Application modules are optional and may be absent. The helper keeps existing paths and emits a warning while skipping missing paths, so hosts, desktop layers, the Home layer, and applications do not fail when an optional or application module is absent. Do not import optional-layer or application modules directly.

Each desktop layer publishes its `provide.my.compositorCandidates` and `provide.my.loginManagerCandidates`; the definition layer validates the selected values against those sets. Hosts bind logical monitor names to compositor outputs through `provide.my.displayBindings`, which supplies the output selector, exact mode, VRR capability, scale, and rotation.

Desktop-specific Home Manager configuration is mounted by the desktop or compositor layer through `home-manager.sharedModules`. Desktop-independent modules belong in `modules/core.nix` or `modules/home/`. Keeping DMS ecosystem modules out of global wiring prevents leftover `dms.service`, `dsearch.service`, `fcitx5-dms-theme-sync`, and `restoreDesktopConfig` activations after switching desktops.

System modules receive `inputs` through `specialArgs`, so they can reference their own desktop inputs directly.

Two cross-cutting switches stay on the NixOS side and are injected into Home Manager where needed. `my.fileManager.useCustom` defaults to `false`, in which case the shared graphical Home defaults install Dolphin and select it for `inode/directory`; setting it to `true` leaves installation and that association to another configured file manager. `my.wine.enableFishOverrides` defaults to `false`; when enabled alongside `modules/optional/wine.nix`, it installs a system-wide Fish fragment that repeats `WINEDLLOVERRIDES=winealsa.drv=d`. The laptop enables it because its login shell is Fish.

`modules/desktop/dms/` and `modules/desktop/noctalia/` both import `modules/optional/xembed-sni-proxy.nix`. The proxy bridges legacy XEmbed tray icons into StatusNotifierItem. It belongs to those desktop layers because they lack an XEmbed tray host; KDE Plasma does not need it.

## Users, locales, and headless hosts

`my.userlist` defaults to `[ ]`, which normalizes to `[ my.username ]`. A non-empty list must contain the owner and must not contain `root`. Every managed user belongs to the fixed `users` group and receives an independent Home Manager profile. `my.admins` lists users in `wheel` and defaults to `[ my.username ]`. `my.inputAccessUsers` lists users granted `input` and `uinput` on graphical hosts and also defaults to `[ my.username ]`. Both permission lists must include `my.username` and contain only entries from the normalized `my.userlist`. `my.passwordlessSudo` remains owner-only; additional admins use the normal `wheel` sudo path. On graphical hosts only the owner joins `video` and `render` by default; other users may request additional groups through explicit NixOS `users.users.<name>.extraGroups` declarations. Headless hosts grant no `input`, `video`, `render`, or `uinput` groups. All managed users join `networkmanager` by default.

`my.hostname` must be one lowercase DNS label of at most 63 characters, not starting or ending with a hyphen and not `localhost`. `my.username` and every `my.userlist` entry must be 1 to 32 lowercase letters, digits, underscores, or hyphens, not starting with a digit or hyphen; `root` is rejected.

`my.locale` defaults to `en_US.UTF-8`. `my.timeZone` uses an explicit value first, then `Asia/Shanghai` when the locale is `zh_CN.UTF-8`, and otherwise leaves the system default unchanged.

`my.noDisplay = true` skips desktop imports, graphical Home Manager modules, input methods, graphical packages, and display-specific evaluations. Architecture tests verify that graphical option values are not forced in this mode.

`my.displayProtocol` defaults to `auto`. The selected compositor and login manager each declare their actual protocol through `provide.my.*`. A host may require `wayland` or `x11`; both sublayers must then match. Unknown protocols are allowed only with `auto` and produce a warning.

## Display policy and output bindings

`provide.my.displayBindings` is keyed by stable logical monitor names. Each graphical host supplies the physical or virtual output selector, exact mode including refresh rate, VRR capability, optional `scale`, and `transform`. A null scale falls back to `my.displayScale`; transform is a counter-clockwise rotation in `0`, `90`, `180`, or `270` degrees. Noctalia's Niri and Umbriel layers read this single mapping and generate `niri/outputs.kdl` and `umbriel/outputs.toml` for Home Manager.

The binding does not model output position, primary selection, mirroring, or flipped transforms. Pixel clocks, GPU selection, and other host-only hardware parameters remain in host configuration.

`provide.my.x11Monitor` names the binding whose effective scale sets the session-wide `Xft.dpi`. When it is null, `modules/core.nix` falls back to `my.displayScale`. X11 has only one DPI resource, so this is an explicit reference choice rather than per-window scaling; monitors with other scales still use their own compositor scale.

## Applications and resources

Shared desktop-independent Home Manager applications include `apps/home-packages.nix`, `apps/ltrace.nix`, and `apps/nixos-rebuild-nom.nix`. The mooling user imports `apps/nvchad/default.nix` even in headless mode. The same user's graphical application modules include `apps/codex-desktop/default.nix`, `apps/ely-office/default.nix`, `apps/wps-office.nix`, `apps/krecorder.nix`, `apps/element-desktop.nix`, `apps/google-chrome.nix`, `apps/qq/default.nix`, and `apps/wechat.nix`; they are not imported in headless mode. The WPS module imports the X11 update-dialog guard, so the guard is installed only with WPS. Host-level modules include `apps/firefox.nix` and `apps/clash-verge.nix`. Shared formatting and personal selection that do not need a separate package definition remain in `apps/home-packages.nix` and `modules/home/<username>/packages.nix`. Base tools such as python3, gcc, and pulseaudio are owned by `modules/system/packages.nix` and are not repeated in the shared Home package list.

The input-only application directories `apps/deepseek-harness/`, `apps/llm-agents/`, `apps/aagl/`, and `apps/zen-browser/` currently declare inputs without adding application modules. Their packages remain exposed by the existing overlays and selected in `modules/home/mooling/packages.nix`.

The final boundary between shared applications, personal package lists, and user modules is still being refined. New application packaging and upstream-specific overrides belong in `apps/`; simple personal package selection may remain in `modules/home/<username>/packages.nix`.

Noctalia payloads are stored under `assets/noctalia/`: Kitty palette, Neovim palette, and GTK glass stylesheets. External WPS guard code is stored at `scripts/optional/wps-update-dialog/guard.py`.

## Fonts, wallpapers, and avatar

Fonts use two levels: system `fonts.packages` for greeters, and user `home.packages` for fontconfig and applications.

Wallpapers are copied by `modules/home/defaults/theme.nix` into `~/.local/share/wallpapers/`. The avatar installed from `assets/<username>/` is exposed as `~/.face`.

The Git SSH signing configuration uses `~/.config/git/allowed_signers`, installed from `assets/mooling/allowed_signers` for the current personal profile.

## NvChad and terminal configuration

Shared SSH client host settings are in `modules/home/defaults/ssh-hosts.nix`, imported by `modules/home/defaults/ssh.nix`, which retains agent and keyring integration. GitHub uses the port 443 endpoint and `~/.ssh/key_<hostname>` by default; a host-specific user module may override a setting, as VMware does for `IdentityFile` with `lib.mkForce`.

`nix4nvchad` packages Neovim and its runtime dependencies. `nvchad-starter` follows `github:Mooling0602/NvCfg`. This repository keeps only `programs.nvchad.enable` and `extraPackages` in `apps/nvchad/default.nix`.

NvCfg declares the base theme in `lua/chadrc.lua` and lets the XDG portal color scheme choose between light and dark variants. Noctalia's `nvim-palette` user template writes the current `surface` role to `~/.local/state/nvim/desktop-palette.lua`. NvCfg reloads that file on `SIGUSR1`.

`programs.nvchad.backup = false` because nix4nvchad copies the store configuration into `~/.config/nvim` on every activation. Enabling backups created one timestamped directory per rebuild, once reaching 110 directories.

Desktop-independent terminal programs, fonts, and preferences live in `modules/home/defaults/terminal.nix`. Theme files and imports belong to each desktop layer.

## DMS with Niri

DMS and Niri runtime files under `~/.config/niri/` and `~/.config/DankMaterialShell/` are managed by the applications. Home Manager must not mount `~/.config/niri/config.kdl` or `~/.config/niri/dms/*.kdl` there.

On `mooling-laptop`, the DMS host extension starts Niri with a temporary wrapper config that includes the application's writable Niri config first and the selected host GPU fragment last. It uses the system or packaged default config if the user config is absent, and does not export `NIRI_CONFIG` to desktop applications. See `MAINTENANCE.md` for the limits and verification.

DMS runs through systemd with `programs.dank-material-shell.systemd.enable = true`. It does not use `niri.enableSpawn`, so a crash is restarted by the user service manager.

The configuration originally ran DMS's snapshot restore activation, but the refactor removed that module. Snapshots under `user_profiles/mooling/desktop-config/` remain for backup and review; they are not restored automatically. Regenerating a DMS snapshot interactively uses `printf "1\n1-3\n1\ny\n" | DMS_PRIVESC=sudo dms setup`; versioning a snapshot copies the changed files from `~/.config/niri/` and `~/.config/DankMaterialShell/` back into `user_profiles/mooling/desktop-config/` and reviews the Git diff.

The Qt theme variables `QT_QPA_PLATFORMTHEME=qt6ct` and `QT_QPA_PLATFORMTHEME_QT6=qt6ct`, together with `QT_WAYLAND_DECORATION=ssd` and `QT_WAYLAND_DISABLE_WINDOWDECORATION=1`, are declared through systemd user session variables so applications started by Niri and DMS receive the same environment. Niri carries the same theme values where required.

## Noctalia desktop layer

On `mooling-laptop`, the normal generation selects the NVIDIA compositor render node and the `intel-compositor` NixOS specialisation selects the Intel render node. This applies to Noctalia Niri and Umbriel, and to DMS Niri when that desktop is selected in the host binding. Umbriel enables its NVIDIA CPU copy fallback only in the NVIDIA mode. The Intel internal panel and NVIDIA PRIME application offload remain configured independently of this selection. systemd-boot lists the specialisation as a separate entry rather than a collapsible submenu.

`modules/desktop/noctalia/` provides Noctalia v5 from Nixpkgs; the pinned version is 5.8.0. It is the C++ v5 shell, rather than the Quickshell v4 shell. It supports `my.compositor = "umbriel"` or `"niri"` and `my.loginManager = "noctalia-greeter"` or `"dux-greeter"`. The defaults are Umbriel and Noctalia Greeter. Both hosts currently select Noctalia. The laptop compiles only the matching PAM helper from the same source; the shell itself comes from the binary cache.

Noctalia reads `~/.config/noctalia/*.toml` first and the GUI-managed `~/.local/state/noctalia/settings.toml` last, so runtime settings override declared defaults. Shared settings live in `modules/desktop/noctalia/shell.nix`; automatic theme handling lives in `theme-auto.nix`.

- The avatar path is `~/.face`, and Noctalia also publishes it through AccountsService.
- Wallpapers are discovered in `~/.local/share/wallpapers/`. The declared default is the dark wallpaper seed; `theme-auto.nix` selects the image after resolving the active mode.
- Palette generation uses `source = "wallpaper"` and `wallpaper_scheme = "m3-content"`. A fixed palette can use `source = "builtin"`.
- Both solar coordinates enable `theme.mode = "auto"`. Without both coordinates the fallback is dark.
- Built-in templates enable Alacritty, btop, Ghostty, GTK 3, GTK 4, KColorScheme, and Qt. Custom templates provide Kitty colors, Niri colors, Umbriel colors, and the Neovim palette. Community templates include fcitx5, fzf, and starship.
- The declared GUI preferences cover the status bar, Dock, hot corner, lock-screen widgets and geometry, calendar, Bluetooth, plugins and plugin widgets, launcher pins and actions, Shell font and rounding, Umbriel overview behavior, clock, battery, media, and network widgets. Runtime credentials and generated wallpaper state remain outside declarative configuration.
- The upstream Niri template is disabled because its hooks modify the shared Niri config. The upstream Kitty template is disabled because its `touch` fails on a read-only Home Manager file. The community Neovim template is disabled because it replaces NvChad's base46 setup.
- Runtime-owned files include `~/.config/gtk-{3,4}.0/noctalia.css`, `~/.config/qt{5,6}ct/colors/noctalia.conf`, `~/.local/share/color-schemes/noctalia.colors`, terminal `noctalia*` theme files, Niri's `noctalia.kdl`, and user-editable `custom.kdl`. The GTK glass stylesheets and their `gtk.css` import are installed as ordinary files so Noctalia can rewrite them.
- `qt.enable` and `qt.qt6ctSettings` declare the read-only `~/.config/qt6ct/qt6ct.conf`, which selects the generated KDE scheme. Theme changes belong in Nix configuration.

### Automatic theme and wallpapers

When both `my.solarLocation.latitude` and `longitude` are set, `theme-auto.nix` derives the mode from sunrise and sunset and switches the wallpaper through Noctalia IPC. The laptop also sets the optional address `赣州`; Noctalia can geocode it online and falls back to the coordinates offline. Without coordinates the theme remains dark. Runtime settings can still override these defaults.

### Session, lock, and authentication

Noctalia runs as a user service through `programs.noctalia.systemd.enable`, bound to the graphical session target. Niri does not need a `spawn-at-startup` entry for the shell.

The laptop uses the independent `noctalia-lock` PAM service, where an empty password can invoke Howdy. The login manager uses the password-based `login` service so the `oo7` keyring can unlock. Both login managers retain `getty@tty2` as an escape path.

Noctalia's polkit agent is enabled explicitly with `shell.polkit_agent = true` because upstream defaults it off. No Niri-flake polkit agent is installed. `noctalia config export | grep polkit` should contain `polkit_agent = true`, and `journalctl --user -u noctalia | grep polkit` should report `registered Polkit authentication agent at /org/noctalia/PolkitAuthenticationAgent` and `polkit authentication agent active`. The agent registers with polkit rather than owning a well-known system bus name, so `busctl --system ... GetNameOwner s org.freedesktop.PolicyKit1.AuthenticationAgent` reporting no owner does not mean it is absent.

After login, `journalctl --user -u niri | grep "loaded config"` should show `~/.config/niri/config.kdl`, and `systemctl --user status noctalia.service` should be active.

### Noctalia Niri configuration

Niri configuration is declarative in `modules/desktop/noctalia/compositor/niri/niri-config.kdl`. Build-time validation runs `niri validate` with the shared config, rendered palette, generated output policy, and custom template in a temporary directory. Relative includes resolve from the path given to Niri, including through a symlink, so build-time checks reproduce the runtime layout. Build-time substitution replaces `@REGION_RECORD@` and `@NIRI_INPUT_PORTAL@` with actual store paths. The validated config contains no username or hostname.

Shared configuration includes:

- `outputs.kdl` for output blocks generated from `provide.my.displayBindings`.
- `host.kdl` for host-specific overrides.
- `noctalia.kdl` as an optional include for generated colors.
- `custom.kdl` as an optional user-editable overlay.

Niri selects the first matching output block. `outputs.kdl` therefore precedes `host.kdl` and `custom.kdl`; declared monitor outputs must be changed through the host declarations rather than a later output block. Host files keep render-device and other non-output settings.

The host config is mounted through `home-manager.sharedModules` with `lib.mkForce` because host desktop directories are system modules. Build-time checks also assert that when `noctalia.kdl` and `custom.kdl` are both present, `niri validate` does not report `optional include not found`; an optional include miss otherwise warns and exits successfully. Missing `custom.kdl` is non-fatal. Existing `custom.kdl` with invalid syntax fails `niri validate` and can make the next login fall back to Niri's built-in defaults, so run `niri validate -c ~/.config/niri/config.kdl` before restarting the session.

`custom.kdl` is seeded from the legacy `~/.config/niri-noctalia/custom.kdl` when present, otherwise from a template. Existing user content and the legacy file are both preserved. `scripts/backup.sh niri-custom-snapshot` and `niri-custom-apply` move it to and from `user_profiles/<username>/niri-noctalia/`; restore validates the snapshot together with real copies of every other KDL file, including `config.kdl`, `outputs.kdl`, `host.kdl`, and `noctalia.kdl`, before replacing the live file. NiriMod runs with `--config` pointing at `custom.kdl`.

### DMS parity choices

The Noctalia layer keeps Niri's XWayland satellite, portal routing, input portal behavior, Qt environment variables, GTK theming package, and the GPU screen recorder polkit rule. It replaces DMS matugen theme references with Noctalia templates, uses Noctalia's color file for Fcitx synchronization, and uses the `noctalia-lock` PAM service for lock authentication.

### Desktop snapshot gap

`user_profiles/mooling/desktop-config/` remains in DMS format. Neither DMS nor Noctalia currently restores it automatically. Noctalia only seeds and manages its Niri `custom.kdl`; a future Noctalia snapshot component should use a separate directory.

## Umbriel compositor

`modules/desktop/noctalia/compositor/umbriel/` is the default compositor for Noctalia. Its configuration is real TOML, installed read-only at `~/.config/umbriel/config.toml`. The generated `outputs.toml` carries display policy, while the laptop's host-specific settings are merged through `hosts/mooling-laptop/desktop/noctalia/umbriel/host.toml` and `host.nix`. Its Niri-specific files are similarly grouped under `hosts/mooling-laptop/desktop/noctalia/niri/`.

The shared config is validated at build time with the same Umbriel package used at runtime, with the generated output file staged alongside it. Both validated files are passed to Home Manager through `extraSpecialArgs` and installed under `~/.config/umbriel/`. Host TOML files are merged through `[include.optional]` and are validated only when `umbriel config validate` is run in the session.

Noctalia renders Umbriel colors through a custom `user.umbriel-colors` template instead of the upstream built-in template, writing `~/.config/umbriel/noctalia.toml`. Umbriel and its portal come from Nixpkgs; no separate flake input is used, preserving `cache.nixos.org` hits. The portal routes ScreenCast, Screenshot, InputCapture, and GlobalShortcuts to `xdg-desktop-portal-umbriel`. The Niri-only InputCapture portal and its escape binding are not installed in this layer.

## XEmbed tray proxy

`modules/optional/xembed-sni-proxy.nix` runs `xembedsniproxy` from Plasma Workspace to bridge XEmbed tray icons into StatusNotifierItem. It is imported by the DMS and Noctalia desktop Home Manager modules.

The upstream 32x32 override-redirect XEmbed container is hidden with `_NET_WM_WINDOW_OPACITY=0`. Compositors that do not apply that property to unmanaged XWayland surfaces show a black square. `patches/plasma-workspace-xembed-sni-proxy-bounding-shape.patch` clears the container's X11 bounding shape while keeping the window mapped for compositing and click handling. Details and removal conditions are in [MAINTENANCE.md](MAINTENANCE.md).

## Time zone, desktop environment, and display boundaries

Input methods and keyboard layouts belong to the system layer. Physical display parameters belong to the host or desktop layer. Host layers combine per-monitor scale, rotation, output selector, exact mode, and VRR capability in `provide.my.displayBindings`; `my.displayScale` remains the fallback for a null scale. `provide.my.x11Monitor` chooses which binding's effective scale supplies the session-wide X11 `Xft.dpi`. Pixel clocks, GPU selection, and other host-only parameters remain in host configuration. Noctalia's Niri and Umbriel compositors consume the bindings and generate their output files. Runtime state written by graphical settings is outside declarative configuration.

## Historical fixes

The following fixes are already part of the configuration and are recorded here so they are not undone accidentally.

| Problem | Resolution |
|---|---|
| Repeated `config.kdl` conflicts | DMS and Niri runtime files are not managed by Home Manager. |
| DMS GUI settings became read-only or disappeared | Removed the declarative DMS session module. |
| Qt applications started by DMS had missing environment variables | Set session variables through systemd user environment. |
| Qt title bars had inconsistent decoration | Set Wayland decoration variables so the compositor provides server-side decorations. |
| Dolphin had no application for "Open With" | Linked the generated `applications.menu`. |
| Noctalia settings window extended past the screen | Disabled floating and maximized the toplevel instead of using maximized-to-edges, which clears rounded corners. |
| First Noctalia activation failed | Seeded the Ghostty theme placeholder before its validation hook runs. |
| KDE Connect had no tray icon | Set `widget.tray.hide_passive = false` in Noctalia. |
| `kdeconnectd` failed at login with no display | Bound its user service to `graphical-session.target`. |
| Bluetooth was unavailable | Enabled `hardware.bluetooth.enable`. |
| File chooser used GNOME | Routed portals through `xdg-desktop-portal-kde` and `portals.conf`. |
| Terminal colors did not follow the desktop theme | Kept desktop-specific theme includes in each desktop layer and shared terminal settings in the Home defaults. |
| DMS did not start with the session | Moved it from Niri startup spawning to systemd supervision. |
| NVIDIA hybrid graphics | Used `hardware.nvidia` with Prime offload. |
| Fcitx5 emitted a Wayland warning | Enabled `waylandFrontend = true`. |

## Known unresolved issue

The transparent shadow border around workspace cards in the Niri overview remains unidentified. It is not caused by the window shadow, recent-windows overlay, or `m3Elevation`.
