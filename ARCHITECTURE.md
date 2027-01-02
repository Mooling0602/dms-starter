# Architecture

This document defines the target architecture. Configuration uses fixed module paths, machine-level abstract settings converge on `config.my.*`, and cross-layer references follow only the directions defined here.

`config.my.*` is abbreviated as `my.*`, and `config.provide.my.*` is abbreviated as `provide.my.*`. The first namespace carries abstract configuration. The second carries internal values provided by layers. Option names use camelCase, such as `noDisplay`, `desktopLayer`, and `userlist`.

## Implementation status

As of 2026-12-25, the status below describes the `refactor!` branch and its pending follow-up changes. The rest of this document describes the target and does not imply that every goal has been implemented or verified at runtime.

### Completed code changes

- The definition layer declares the new `my.*` options for users, localization, headless mode, and desktop selection, together with assertions for host identity, users, location, and desktop loading.
- The definition layer validates `my.hostname` as one lowercase DNS label and `my.username` and every `my.userlist` entry as portable lowercase login names. The shared Home package list no longer repeats base tools already declared by the system layer.
- System users and Home Manager wiring support multiple users. An empty user list falls back to the owner. Time zones use an explicit value, a locale-derived value for Chinese, or the system default.
- User permissions are explicit. `my.admins` and `my.inputAccessUsers` default to the owner, validate against the normalized managed user list, and grant administrator or graphical input-device access to named users. Non-owner accounts receive neither by default.
- Noctalia uses the generic desktop, compositor, and login-manager options. DMS and KDE use the revised desktop wiring and split sublayers. Each compositor and login manager declares its display protocol, each desktop layer publishes its candidate sets, and the definition layer validates the selected values.
- Noctalia's Niri and Umbriel compositors consume `provide.my.displayBindings`. Hosts combine display policy with physical output information in that internal mapping, and the desktop layer generates the compositor output configuration from it.
- Headless mode is wired into hosts and shared modules, avoiding graphical configuration. The DMS desktop snapshot restore module was removed; standalone backup scripts and existing snapshots remain.
- `apps/` now contains shared applications, custom packaging, and application-specific overrides. The boundary between application modules and personal package lists is still being refined.
- The DMS and Noctalia desktop layers import `xembed-sni-proxy`. Noctalia template payloads live under `assets/noctalia/`, and external optional-module scripts live under `scripts/optional/`.
- `platforms/default.nix` maps `x86_64-linux` to the repository root and `aarch64-linux` to `platforms/aarch64-linux/`. Each is a separate flake with its own generated `flake.nix`, `flake.lock`, and `nixosConfigurations`. Sharing declarations does not force matching revisions or require one flake to consume the other.

### Verification and remaining work

- Offline evaluation covers identifiers, multiple users, permissions, headless mode, time zones, display protocols, laptop GPU wrappers, Noctalia combinations, and input declarations. Run `check-flake-file` separately for each entry. Successful evaluation does not prove runtime behavior.
- The `mooling-laptop` system toplevel has been built without activation or a persistent result link. The refactored configuration has not been switched to or exercised as a running desktop. DMS and KDE runtime behavior remains unverified.
- `AGENTS.md` contains coding rules only. Current project facts are in `CONTEXT.md`. Documentation uses English base files and Simplified Chinese `.zh.md` translations, except `AGENTS.md` and `CONTEXT.md`, which have no translations. Application ownership still has an open question below; the multi-user permission policy is defined by `my.admins` and `my.inputAccessUsers`.
- The refactor branch includes mainline fixes for zram, earlyoom, and smartd notification conflicts. Those changes run on the main configuration. The refactor worktree passes offline host evaluation, the evaluation tests, and a build without activation; runtime behavior remains unverified.

## Design goals

- `my.hostname` identifies one complete installation and corresponds to `hosts/<my.hostname>/`. Multiple machines share modules and keep differences in host directories.
- Configuration is grouped into layers with fixed paths, clear responsibilities, and cross-layer references limited to the directions declared here.
- Only `my.*` carries abstract configuration. Hardware, peripherals, kernels, and network interfaces remain in the host layer instead of entering `my.*`.
- Layers interact through options, `imports`, and Home Manager mount points instead of conventions outside the directory structure.

## Layer overview

| Layer | Module path |
|---|---|
| Abstract configuration and definition layer | `definition/` |
| Host layer | `hosts/<config.my.hostname>/` |
| System layer | `modules/system/` |
| Bootloader layer, part of the system layer | `modules/system/bootloader/<config.my.bootloader>/` |
| Home layer | `modules/home/` |
| User layer | `modules/home/<config.my.username>/` |
| Desktop layer | `modules/desktop/` |
| Login-manager layer | `modules/desktop/<config.my.desktopLayer>/login-manager` |
| Compositor layer | `modules/desktop/<config.my.desktopLayer>/compositor` |
| Optional layer | `modules/optional/` |
| Patch layer | `patches/` |
| Applications layer | `apps/` |

Other directories are not layers: `overlays/` holds Nixpkgs overlays, `utils/` holds build-time helpers, `scripts/` holds operational scripts, `tests/` holds cross-layer checks, `assets/` holds resources, and `user_profiles/` holds runtime snapshots. `modules/core.nix` is the global wiring point rather than a layer. Definitions-layer checks live in `definition/tests/`.

## config.my options

The definition layer is the only place that defines `my.*` options. Other layers may set or read option values according to their responsibilities. The table lists options, definitions, and constraints.

| Option | Definition | Type and default |
|---|---|---|
| `config.my.hostname` | Unique installation identifier, matching the host directory | string, required |
| `config.my.bootloader` | Installer selected by hosts importing the bootloader layer | enum `systemd-boot`, `grub`, no default |
| `config.my.username` | Owner user | string, required |
| `config.my.userlist` | Multi-user list under one `users` group | list of string, default `[ ]` |
| `config.my.admins` | Administrator list granted `wheel` | list of string, default `[ my.username ]` |
| `config.my.inputAccessUsers` | Users granted `input` and `uinput` on graphical hosts | list of string, default `[ my.username ]` |
| `config.my.passwordlessSudo` | Whether the owner may run sudo without a password | bool, default `false` |
| `config.my.locale` | System locale | string, default `en_US.UTF-8` |
| `config.my.timeZone` | Explicit time zone | nullable string, default `null` |
| `config.my.solarLocation` | Location for automatic day/night selection | nested `latitude` and `longitude`, both float or null, defaults null |
| `config.my.noDisplay` | Whether the host runs without a graphical desktop | bool, default `false` |
| `config.my.displayScale` | Default scale for outputs whose binding leaves `scale` null | float, default `1.0` |
| `config.my.displayProtocol` | Host display-protocol policy | enum `auto`, `wayland`, `x11`, default `auto` |
| `config.my.desktop` | Host base desktop, also the single desktop when multi-desktop mode is off | string, required by the desktop selector |
| `config.my.multipleDesktops` | Build the enabled desktop list | bool, default `true` |
| `config.my.enabledDesktopLists` | Registered desktop module names including the base | string list, default `[]`, ignored in single desktop mode |
| `config.my.desktopLayer` | Active desktop in this boot target | string, required for graphical hosts |
| `config.my.defaultCompositor` | Default compositor for login, also exposed as `my.compositor` | string, nullable, desktop default |
| `config.my.compositors` | Login sessions configured within the selected desktop | list of unique strings, defaults to the default compositor alone |
| `config.my.loginManager` | Selected login manager within the desktop layer | string, nullable, desktop default |
| `config.my.fileManager.useCustom` | Leave selection of the default file manager to another module | bool, default `false` |
| `config.my.wine.enableFishOverrides` | Install the system-wide Fish override for Wine environment variables | bool, default `false` |

### Internal layer options

Values supplied by layers use `provide.my.*`. The definition layer currently declares these options, and the relevant desktop or sublayer supplies their values.

| Option | Definition | Type and default |
|---|---|---|
| `provide.my.compositorCandidates` | Compositors provided by the selected desktop layer | list of strings, default `[ ]` |
| `provide.my.bootProfiles` | Ordered desktop IDs and titles with GPU choices mapped to direct specialisations or the base system | list of submodules, default `[ ]` for the native menu |
| `provide.my.loginManagerCandidates` | Login managers provided by the selected desktop layer | list of strings, default `[ ]` |
| `provide.my.compositorDisplayProtocol` | Protocol shared by the enabled compositors | nullable string, default `null` |
| `provide.my.loginManagerDisplayProtocol` | Protocol declared by the selected login manager | nullable string, default `null` |
| `provide.my.desktopImplementationLoaded` | Whether a desktop implementation was imported | bool, default `false` |
| `provide.my.x11Monitor` | Logical monitor whose effective scale sets the session-wide X11 `Xft.dpi` | nullable non-empty string, default `null` |
| `provide.my.displayBindings` | Host bindings from logical monitor names to output selector, exact mode, VRR capability, scale, and rotation | attrset of submodules, default `{ }`; `scale` defaults null, `transform` defaults `0` |

### Users

- The default group is fixed to `users`. It is not configurable and does not vary by host. Third-party users and groups required by programs are exempt.
- `my.username` is the owner. `my.userlist` lists additional users managed by this configuration. An empty list normalizes to `[ my.username ]`, and a non-empty list must include the owner.
- If a managed username collides with a program-created user, behavior is undefined. The configuration does not detect collisions, so operators must check before deployment.
- `my.admins` lists users with administrator access through `wheel` and defaults to `[ my.username ]`. Every entry must belong to the normalized `my.userlist`, and the list must include `my.username`. Additional admins use the normal `wheel` sudo path; `my.passwordlessSudo` remains an owner-only option. Each managed user receives an independent Home Manager profile.
- `my.inputAccessUsers` lists users granted `input` and `uinput` on graphical hosts and defaults to `[ my.username ]`. It follows the same managed-user and owner-inclusion rules. Only the owner receives `video` and `render` by default; other users may receive additional groups through explicit NixOS `users.users.<name>.extraGroups` declarations. Headless hosts grant no `input`, `video`, `render`, or `uinput` groups. All managed users retain `networkmanager` by default.

### Locale and time zone

- `my.locale` uses `language_REGION.encoding` and defaults to `en_US.UTF-8`. Chinese environments use `zh_CN.UTF-8`.
- Time-zone resolution uses an explicit `my.timeZone` first. When it is omitted and `my.locale` is `zh_CN.UTF-8`, the derived value is `Asia/Shanghai`. Otherwise the system default remains, normally UTC.
- Input methods and keyboard layouts belong to the system layer and are not declared in `my.*`.

### Graphics and display protocol

- `my.noDisplay = true` skips graphical configuration. `my.desktopLayer`, `my.displayProtocol`, both sublayer protocol declarations, `my.defaultCompositor`, `my.compositors`, `my.loginManager`, `my.displayScale`, `provide.my.x11Monitor`, and `provide.my.displayBindings` are not required.
- For a graphical host, `my.desktopLayer` is required. Enabled compositors must agree on one non-`auto` protocol. The login manager declares its own protocol.
- `my.displayProtocol = "auto"` allows the two sublayers to use different protocols. A sublayer value other than `wayland` or `x11` emits `Unknown display protocol, use on your own risk.` and requires the host policy to remain `auto`. A sublayer declaring `auto` fails with `'auto' can be only declared in config.my.displayProtocol.`
- A host requiring `wayland` or `x11` requires both sublayers to declare that protocol. A compositor mismatch reports `Host require <protocol> display protocol.` A login-manager mismatch reports `Set config.my.displayProtocol to 'auto' to allow different display protocol with Compositor Layer.`
- The selected desktop layer publishes `provide.my.compositorCandidates` and `provide.my.loginManagerCandidates`. The definition layer rejects a selected value outside the corresponding set. Selection must still refer to an imported sublayer whose conditional configuration is enabled.

### Displays

- `my.displayScale` is the global HiDPI fallback for output bindings whose `scale` is `null`.
- `provide.my.displayBindings` is an attrset keyed by stable logical monitor names. Each host entry supplies the compositor output selector, exact mode including refresh rate, VRR capability, an optional `scale` defaulting to `null`, and a `transform` with integer values `0`, `90`, `180`, and `270` for counter-clockwise rotation, defaulting to `0`.
- Virtual displays are treated like physical displays. Outputs such as VMware `Virtual-1` use the same policy.
- Host layers also retain pixel clocks, GPU selection, and other hardware parameters that are not part of the binding.
- Noctalia's Niri and Umbriel compositors generate `niri/outputs.kdl` and `umbriel/outputs.toml` from `provide.my.displayBindings`. The binding does not model output position, primary selection, mirroring, or flipped transforms.
- X11 has one session-wide DPI resource. `provide.my.x11Monitor` selects a binding whose effective scale sets `Xft.dpi`; when it is `null`, Home Manager uses `my.displayScale`. Monitors with other scales still use their own compositor scales, so X11 applications remain globally bound to the selected reference.

### Desktop layers and sublayers

- Each graphical boot target selects exactly one implementation from `modules/desktop/implementations.nix` and sets `my.desktopLayer`. Optional host extensions live in `hosts/<host>/desktop/<name>/default.nix`. Headless hosts import neither.
- Pass `my.desktop` to `modules/desktop/selection.nix` as a static host declaration. The selector imports the base from that declaration and publishes the same value as `config.my.desktop` in all targets. In multi-desktop mode, `my.enabledDesktopLists` must include the base and at least one other desktop without duplicates. The base comes first in the generated profiles, followed by the remaining desktops in list order.
- Only `my.multipleDesktops = false` selects the base alone. GPU choices remain host-specific. Without a GPU selector, a single desktop has no specialisations. Neither mode changes `my.compositors`. A direct specialisation for another desktop disables the inherited implementation and extension by path before importing the replacement pair. A child never publishes its own menu.
- A desktop layer provides `compositor/` and `login-manager/` sublayers. They cannot be used as independent top-level desktop layers or reused across desktop layers as composition units.
- Sublayers are imported statically. `mkIf` enables each member of `my.compositors` and the selected `my.loginManager`. `imports` cannot read `my.*`.

### Solar location

- `my.solarLocation.latitude` and `longitude` default to null and are never geolocated automatically. If one is set, both must be set.
- Omitting coordinates must not block evaluation, building, or runtime. Desktops and login managers provide a dark fallback without coordinates. Runtime settings may override declared defaults.

## Layer definitions and cross-layer references

### Abstract configuration and definition layer

- Path: `definition/`, with its entry point at `definition/default.nix` and its offline option checks under `definition/tests/`.
- Responsibility: define `my.*`, current `provide.my.*` options, defaults, and assertions.
- Cross-layer references: this layer provides option definitions and does not provide configuration declarations. It does not import system-layer modules; hosts import its entry module explicitly.

### Host layer

- Path: `hosts/<config.my.hostname>/`.
- Responsibility: physical hardware, network, peripheral details, identity, and static module selection.
- Cross-layer references: a host may provide user-layer declarations in `hosts/<host>/users/<username>.nix`, desktop-specific additions in `hosts/<host>/desktop/<name>/`, and imports of system, home, optional, and application modules.
- Constraints: the directory name is `my.hostname`. For directories with `default.nix`, `flake-file.nix` reads `meta.nix` and filters by `system` before loading host modules. The target defaults `nixpkgs.hostPlatform`. Module selection uses static `let` bindings.

### System layer

- Path: `modules/system/`.
- Responsibility: operating-system modules and base configuration shared by all users and desktops.
- Cross-layer references: system modules may provide user declarations.
- Structure: user creation lives in `modules/system/users.nix`, and Home Manager wiring lives in `modules/core.nix`.
- Constraints: desktop-independent Home Manager imports belong in `modules/core.nix`. Desktop-specific services and activation steps must stay in desktop layers.

### Bootloader layer

- Path: `modules/system/bootloader/`, a sublayer of the system layer. Hosts import this entry point and select `my.bootloader`. Both implementations are imported statically, only the selected installer is enabled.
- Hosts own disk and firmware constraints, ESP paths, device trees, extra EFI assets and the available boot combinations. The bootloader never imports a desktop, chooses a login manager or changes a render device.
- The desktop selector generates direct specialisations and `provide.my.bootProfiles` from the same choices. One boot target needs no profiles. Without a GPU selector, each desktop has one variant with `gpu = null`. This is independent of `specialisation = null`, which identifies the base system exactly once in the first profile.
- Both backends validate nonempty profiles. Desktop IDs and GPU choices within a desktop must be unique. Each direct specialisation must appear exactly once under its actual desktop. Hosts validate device assignments. Login sessions do not create additional boot targets.
- systemd-boot uses its native generation menu. GRUB shows only dimensions with multiple choices. With one desktop, GPU entries appear at the top level. With multiple desktops, each desktop is either a direct entry or a submenu of GPUs. On timeout GRUB follows the default at each level without a duplicate shortcut. Native recovery and generation history remain available.
- Each level accepts only currently available IDs, otherwise it selects the first candidate. Normal profile boots save the desktop only when multiple desktops are enabled and the GPU only when that desktop offers a choice. Disabling a dimension leaves its stored preference intact. One-time boots, native recovery and history do not save preferences. A failed preference write must not block the selected boot commands.
- GRUB profiles require a one-to-one match with native Linux entries by resolved `init` path. A mismatch or failed syntax check aborts replacement of the freshly generated native menu.
- Switching installers must not remove the previous EFI loader, its menu or its firmware entry. EFI GRUB does not take over the removable path or modify NVRAM. Selecting an installer does not select a firmware boot target. Preserve a known working system closure independently of generation garbage collection before a migration.

### Home layer

- Path: `modules/home/`.
- Responsibility: desktop-independent Home Manager integration and shared defaults.
- Cross-layer references: the Home layer declares the mount point for user modules while remaining independent of any particular user.
- Structure: `modules/home/default.nix` imports shared defaults, personal modules when present, and host-specific per-user modules.
- The shared graphical default installs Dolphin and Kate. `modules/home/defaults/xdg.nix` owns their MIME associations and the `text/html` Chrome exception; `file-manager.nix` and `text-editor.nix` only install packages. Headless users keep MIME management disabled.
- Constraints: desktop-specific Home Manager modules are mounted through `home-manager.sharedModules` by the desktop or compositor layer.

### User layer

- Path: `modules/home/<config.my.username>/`.
- Responsibility: personal preferences and package selection for one user.
- Cross-layer references: none. A user layer imports declarations from other layers.
- Constraints: system and desktop layers must not depend on a user layer. Managed users are independent.

### Desktop layer

- Path: `modules/desktop/<name>/`.
- Responsibility: final graphical desktop behavior and user experience. Its compositor and login-manager sublayers declare their own display protocols.
- Cross-layer references: may provide system-layer and Home layers; must provide login-manager and compositor sublayers.
- Constraints: desktop-specific Home Manager configuration is mounted through `home-manager.sharedModules`. The implementation asserts `my.desktopLayer == baseNameOf ./.`. `provide.my.desktopImplementationLoaded` provides the fallback check. A boot target must not inherit another desktop's Home Manager modules. Desktop inputs live in `modules/desktop/<name>/input.nix` and are listed explicitly in the input inventory.

### Login-manager layer

- Path: `modules/desktop/<desktop>/login-manager`.
- Responsibility: login-manager definition and configuration.
- Cross-layer references: sublayer of a desktop layer; may provide system-layer configuration because the login manager needs system privileges.
- Constraints: enabled conditionally by `my.loginManager`, declares `provide.my.loginManagerDisplayProtocol`, and receives its default and candidate set from the desktop layer. Escape paths and runtime constraints belong to the sublayer.

### Compositor layer

- Path: `modules/desktop/<desktop>/compositor`.
- Responsibility: compositor definition, configuration, and features.
- Cross-layer references: sublayer of a desktop layer; may provide system-layer and Home layers.
- Constraints: each compositor has its own directory. `system.nix` holds system configuration, and `home.nix` is mounted through `home-manager.sharedModules`. Each enabled compositor declares `provide.my.compositorDisplayProtocol` and uses its standard configuration path. Session specific portal routes follow the active compositor, not `my.defaultCompositor`.

### Optional layer

- Path: `modules/optional/`.
- Responsibility: composed feature declarations such as gaming, device integration, and biometric authentication. Some modules target system scope and some target user scope.
- Cross-layer references: determined by the upstream module and by the importing layer.
- Constraints: do not add abstract options or change upstream semantics. External scripts must be in `scripts/optional/<module>/`. Import optional-layer modules through `optionalImports` from `utils/optional_import.nix`, which keeps existing paths and warns while skipping missing ones. Do not import them directly.

### Patch layer

- Path: `patches/`.
- Responsibility: Git patches for missing upstream functionality or bugs.
- Cross-layer references: none.
- Constraints: patches declare no layer and are referenced by overlays or package overrides. `MAINTENANCE.md` records the reference and removal condition.

### Applications layer

- Path: `apps/`.
- Responsibility: package and configure applications from Nixpkgs or external flakes for system or Home Manager use.
- Cross-layer references: determined by the upstream module; custom packaging may provide system-layer or Home layers.
- Constraints: installation and configuration only. Desktop and user preferences stay outside the application module. An application has one owning module. Application modules are optional. Import application modules through `optionalImports` from `utils/optional_import.nix`, which keeps existing paths and warns while skipping missing ones. Do not import them directly. Application and category inputs, including package sources and overlays, live in `apps/<name>/input.nix`. List each fragment in the shared or platform inventory. Declaring an input does not install an application. Guard unsupported packages and modules before accessing their inputs. Base system tools remain in `modules/system/packages.nix`, and the shared Home package list does not repeat packages already declared there.

## Cross-layer reference matrix

| Provider | Allowed consumers |
|---|---|
| Abstract configuration and definition layer | Defines options and defaults; provides no configuration declarations |
| Host layer | User, desktop, system, and Home layers |
| System layer | User layer |
| Home layer | Provides the user-layer mount point; does not depend on a particular user |
| User layer | None |
| Desktop layer | System and Home layers; provides login-manager and compositor sublayers |
| Login-manager layer | System layer |
| Compositor layer | System and Home layers |
| Optional layer | Determined by upstream modules and importers |
| Patch layer | Not applicable |
| Applications layer | Determined by upstream modules; custom packaging may provide system or Home layers |

## Wiring mechanics

- Nix resolves literal inputs before module evaluation. Root `inputs.nix` merges shared declarations and fragments with the additional paths in `platforms/<system>/inputs.nix`, rejecting duplicate names. Keep each `input.nix` beside its owner. There is no implicit discovery.
- Both flakes use `flake-file.nix` and `outputs.nix` without flake-parts. The target determines the generated file and host set. The machine running `write-flake` or `check-flake-file` can use either supported system. Regenerate both entries after shared changes, following [MAINTENANCE.md](MAINTENANCE.md).
- System declarations enter through host `imports`.
- Desktop-independent Home Manager declarations enter through `modules/core.nix` and `home-manager.users.<name>.imports`.
- Desktop and compositor Home Manager declarations enter through `home-manager.sharedModules`.
- The outputs function in `flake-file.nix` injects `hostname` and `inputs` through `specialArgs`. `modules/core.nix` injects `hostname`, `fileManager`, `locale`, `noDisplay`, `x11DisplayScale`, and `solarLocation` through `home-manager.extraSpecialArgs`; each managed user receives its own `username` through `_module.args.username`.
- `imports` evaluates before `config`. Layer selection therefore uses static imports and `mkIf`, never `config.my.*` for paths.
- Desktop-specific Home Manager modules and activation steps must not enter `modules/core.nix`.

## Validation rules

1. `my.hostname` matches the `hosts/` directory name and is a lowercase DNS label of at most 63 characters, using only letters, digits, and hyphens, not starting or ending with a hyphen, and not `localhost`.
2. `my.username` belongs to the normalized user list. `my.username` and every `my.userlist` entry are 1 to 32 characters using lowercase letters, digits, underscores, or hyphens, and must not start with a digit or hyphen. `root` is rejected.
3. An empty `my.userlist` normalizes to `[ my.username ]`; the default group is `users`.
4. Without a display, graphical options are not forced or required.
5. For graphical hosts, `my.desktopLayer` is selected and its implementation is imported.
6. The compositor and login manager each declare a non-`auto` protocol. An explicit host protocol requires both to match. Unknown protocols are allowed only with `auto` and emit a warning.
7. `my.compositors` contains the default, has no duplicates, and is a subset of the desktop's candidates. `my.loginManager` must also belong to its candidate set.
8. Time zones resolve from explicit value, Chinese locale fallback, then system default.
9. Solar coordinates are both set or both omitted. Consumers provide a dark fallback when omitted.
10. Desktop implementations assert `my.desktopLayer == baseNameOf ./.` and use `provide.my.desktopImplementationLoaded` as a fallback.
11. `my.admins` and `my.inputAccessUsers` include `my.username` and contain only entries from the normalized `my.userlist`.

## Outside my.*

- Hardware, peripherals, kernel parameters, network interfaces, and disks remain in the host layer.
- Input methods and keyboard layouts belong to the system layer.
- Physical display parameters and compositor output configuration belong to the host or desktop layer. `provide.my.displayBindings` carries per-monitor scale, rotation, output selector, exact mode, and VRR capability; host layers retain pixel clocks, GPU selection, and other hardware parameters.
- Compositor and login-manager implementation details stay in their sublayers.
- Application package lists belong to the application, personal, or system layer according to scope.
- Runtime files written by graphical settings are not part of declarative configuration.

## Renames and migrations

| Previous | Target | Status |
|---|---|---|
| `my.hostname` | `my.hostname` | Kept |
| `my.username` | `my.username` | Kept |
| `my.desktop` | `my.desktop` and `my.desktopLayer` | Host base and active boot target respectively, not aliases |
| `my.noctalia.compositor` | `my.compositor` | Moved to the generic desktop namespace |
| `my.noctalia.loginManager` | `my.loginManager` | Moved to the generic desktop namespace |
| `my.displayScale` | `my.displayScale` | Kept as the fallback for bindings without an explicit scale |
| `my.solarLocation` | `my.solarLocation` | Kept |
| `my.desktopImplementationLoaded` | `provide.my.desktopImplementationLoaded` | Moved to internal namespace |
| None | `my.userlist` | Added |
| None | `my.admins` | Added for explicit administrator access |
| None | `my.inputAccessUsers` | Added for explicit graphical input access |
| None | `my.locale` | Added |
| None | `my.timeZone` | Added |
| None | `my.displayProtocol` | Added as host policy with sublayer declarations |
| None | `my.noDisplay` | Added as the graphical-mode switch |
| None | `provide.my.compositorCandidates` and `provide.my.loginManagerCandidates` | Added as desktop-provided internal candidate sets |
| None | `provide.my.x11Monitor` | Added as the explicit reference monitor for the session-wide X11 DPI |
| None | `provide.my.displayBindings` | Added as the host-to-compositor output binding, including optional scale and rotation |
| `modules/home/defaults/` | Shared Home layer | Kept |
| `modules/home/<user>/` | User layer | Kept |
| Scattered application package modules | `apps/` | Migration in progress |
| External optional-module scripts | `scripts/optional/<module>/` | Migrated for WPS guard |

## Open questions

- Application ownership, duplicate declarations across layers, and the boundary with personal package lists remain undecided.
