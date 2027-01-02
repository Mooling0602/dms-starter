# Project context

This file records the repository layout, current design decisions, and operational facts that coding agents need. Rules for agents live in [AGENTS.md](AGENTS.md). Target architectural boundaries live in [ARCHITECTURE.md](ARCHITECTURE.md), and temporary patches or upstream workarounds live in [MAINTENANCE.md](MAINTENANCE.md).

## Repository map

- `hosts/<hostname>/`: machine-specific configuration. The directory name is injected as `hostname` and must match `my.hostname`. Each host declares its owner in `my.username`, passes `my.desktop` to the desktop selector, and controls graphical imports with a static `noDisplay` binding. Each host imports its own `boot.nix` to select `my.bootloader` and declare device-specific firmware, kernel, driver, resume, and emulation settings.
- `platforms/default.nix`: maps `x86_64-linux` to the repository root (`mooling-laptop`, `vmware`) and `aarch64-linux` to `platforms/aarch64-linux/` (`mooling-mipad5`). Each entry has a generated `flake.nix` and an independent `flake.lock`.
- `inputs.nix`: merges shared declarations and explicit fragment paths with the additional paths in `platforms/<system>/inputs.nix`. Duplicate names are errors.
- `flake-file.nix`: generates each entry and discovers hosts with `default.nix`, filtering by `hosts/<hostname>/meta.nix`'s `system` before evaluating modules. It defaults `nixpkgs.hostPlatform` to the target and passes `hostname` and `inputs` through `specialArgs`.
- `outputs.nix`: evaluates the shared flake-file module without flake-parts. Both entries expose `write-flake` and `check-flake-file` for either maintenance system, but only `nixosConfigurations` for the target. `write-inputs` would overwrite the shared inventory and is not exposed.
- `definition/`: top-level definition layer. `definition/default.nix` declares the abstract options, defaults, assertions, and warnings; its offline option checks live under `definition/tests/`.
- `modules/system/`: system-wide modules shared by all users and desktops.
- `modules/system/bootloader/`: system sublayer selecting the `systemd-boot/` or `grub/` installer. Its public selector and internal profile contract live in `definition/bootloader.nix`.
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

## Platform inputs and host boundaries

Run `nix run .#write-flake` for x86 or `nix run '.?dir=platforms/aarch64-linux#write-flake'` for ARM from the repository root. Regenerate both after shared input or metadata changes. Stage the sources and generated files, and review each lock separately as described in [MAINTENANCE.md](MAINTENANCE.md). Never copy the root lock over the tablet lock.

The ARM entry keeps system Nixpkgs at `c4761e97a7a1`. `hosts/mooling-mipad5/input.nix` supplies `nabu` for the hardware profile, `7.4.0-krjy` CI kernel, matching DTB and default UCM2 profiles. The board module manages the speaker route in both duplex `HiFi` and playback-only `HiFi-Playback` without setting amplifier gain. It sets initial WirePlumber levels for the built-in card to 25% playback and 100% capture. Saved route volumes take precedence. The host does not install the optional SLPI image. `nabu-system` still supplies firmware and device utilities, not the kernel or application set. Its transitive Codex lock entry does not install Codex. Only x86 adds the Codex Desktop fragment. Only ARM adds the tablet hardware fragment. Both platforms include the DeepSeek Harness fragment and lock its release dependencies independently.

The tablet uses one graphical configuration without a specialisation. `hosts/mooling-mipad5/hardware.nix` permits Iris firmware boot on device open, enables cacheable CAPTURE MMAP buffers and pins the SHA-256 of the uncompressed Venus image. The board module verifies the merged firmware at build time. `hosts/mooling-mipad5/iris.nix` restricts Iris nodes to root, excludes them from V4L identification and disables WirePlumber video capture discovery in the main profile.

The tablet uses a 270 degree transform on `DSI-1` in both Umbriel and Noctalia Greeter, with session scale 2 and an explicit `ktz8866-backlight` mapping. Its graphical configuration alone adds the oo7 prompt helper and adjusts `passwd` PAM ordering. Fresh installations need a separately configured login method. No initial tablet password is supplied.

Nix resolves literal inputs before module evaluation. Keep each `input.nix` fragment beside its owner and list it explicitly. NvChad keeps `nvcfg` and `nix4nvchad` together in `apps/nvchad/input.nix`. `dw-proton` lives in `apps/dw-proton/input.nix` because it is an application input, while `modules/optional/gaming.nix` consumes it. The DMS layer keeps `dms`, `dgop`, `danksearch`, and `dankcalendar` in `modules/desktop/dms/input.nix`; `dgop` is retained for the DMS desktop layer. `apps/deepseek-harness/input.nix` owns `deepseek-harness-linux`, whose `dsh` and `dsh-desktop` packages are exposed by `overlays/custom-packages.nix`. `apps/llm-agents/input.nix` owns the AI tool source `llm-agents`, which provides `pi`, `opencode`, and `opencode-desktop`; it belongs in the application layer even though it is a package source because it only serves AI tools. `apps/aagl/input.nix` owns `aagl`, whose anime game launcher overlay is included by `overlays/default.nix` and provides `sleepy-launcher` and related packages. `apps/zen-browser/input.nix` owns `zen-browser`, exposed by `overlays/custom-packages.nix`. Shared infrastructure (`nixpkgs`, `home-manager`, and the `flake-file` generator), the shared compositor package source `niri`, and the general package source `nix-packages` remain in `inputs.nix`.

`apps/axolotl-launcher/input.nix` selects a stable release of the official Axolotl Launcher Git flake with its submodules and upstream dependency pins. `overlays/custom-packages.nix` exposes its default package as `axolotl-launcher`. Home Manager installs it for `mooling` on graphical hosts, where `modules/system/nix.nix` enables the official `axlmc` cache.

## Laptop data storage

On `mooling-laptop`, `/data` mounts the `@data` subvolume of the root Btrfs filesystem. It shares free space with `/` and `/home` but is a separate required mount. The Steam launcher and Home Manager verify both the filesystem UUID and the subvolume path at `/data`.

## Bootloader selection and recovery

The laptop selects UEFI GRUB and the tablet uses systemd-boot, both with a ten-generation limit. The tablet owns its ESP mount, disabled EFI variable writes, DTB, rotation driver and Android entry. VMware keeps BIOS GRUB on `/dev/sda` with the native menu. Run `nix eval --offline --impure --json --file tests/systemd-boot-eval.nix` from the repository root to check the laptop's systemd-boot fallback and the tablet without activation.

On the laptop, only `my.bootloader` in `hosts/mooling-laptop/boot.nix` selects the backend. `hosts/mooling-laptop/desktop/default.nix` sets `my.desktop = "noctalia"` and `my.enabledDesktopLists = [ "noctalia" "dms" ]`. `desktop/variants.nix` supplies the NVIDIA and Intel choices, child GPU configuration and base tag to the shared selector. The Intel base (`specialisation = null`) has the `noctalia-intel` tag and remains the systemd-boot default. The direct children are `noctalia-nvidia`, `dms-intel` and `dms-nvidia`. GRUB prefers NVIDIA first without a saved GPU choice. Setting `my.multipleDesktops = false` leaves only the base and its NVIDIA child. Verify both modes with `nix eval --offline --impure --json --file tests/laptop-desktops-eval.nix`.

`modules/desktop/selection.nix` generates both direct children and `provide.my.bootProfiles`. One system target keeps the native menu. Multiple desktops without a GPU selector have one `gpu = null` variant each. `definition/bootloader.nix` checks nonempty manifests for both backends. The laptop also checks each target's actual compositor GPU. The GRUB renderer matches the current generation's native Linux commands by resolved `init` path and retains native entries for recovery.

GRUB uses `desktop-<id>` and `gpu-<choice>` as stable menu IDs. With one desktop the GPUs are top level. With more than one desktop, only those with multiple GPUs open submenus. Ordinary entries save `last_desktop` only in multi-desktop mode and `last_gpu_<id>` only where multiple GPUs are available. Hyphens in environment keys become underscores. After NixOS consumes `next_entry`, `boot_once` protects both the remaining menu path and stored preferences. Native recovery and history bypass these writes.

`tests/grub-native.nix` exercises the pinned NixOS menu writer and profile hook with synthetic systems and a recording stub for `grub-install`. `tests/grub-preferences.nix` boots the resulting menus in QEMU with OVMF, a disposable FAT32 image and serial probes. `tests/grub-efi.nix` runs the native installer in an isolated NixOS guest and boots two real headless generations from GPT, FAT32 and Btrfs. Its fixture registers a separate GRUB entry only in private OVMF variables, verifies the old systemd-boot path and checks actual system closures, not rendering or login. See `MAINTENANCE.md` for verification and remaining deployment checks.

Keep Secure Boot disabled. The [laptop migration plan](hosts/mooling-laptop/GRUB.md) uses independent UEFI entries for GRUB and Linux Boot Manager, not cross-menu entries. The GRUB installer uses a separate vendor directory and does not register an entry or change boot order. After protecting the old system and verifying the files, register GRUB once with separate approval. Routine rebuilds do not repeat registration. Select Linux Boot Manager in firmware to return to systemd-boot. Leaving EFI files in place does not protect the referenced system closure from weekly garbage collection.

## Layering and Home Manager wiring

`definition/default.nix` defines public `my.*` options and internal `provide.my.*` flags. Full option definitions and validation rules are in [ARCHITECTURE.md](ARCHITECTURE.md).

`modules/desktop/selection.nix` reads the base import from the static host declaration, not the NixOS fixpoint. `my.desktop` stays constant across targets. `my.multipleDesktops` defaults to true and requires at least two distinct registered names in `my.enabledDesktopLists`, including the base. Reordering the list does not change the base. VMware and the tablet explicitly disable multi-desktop mode and supply no GPU variants. Each has one NixOS target per generation, independent of login session count.

Desktop implementations assert that `my.desktopLayer` matches their own directory name and set `provide.my.desktopImplementationLoaded`. Compositors and login managers are imported statically and enabled through conditional configuration.

`modules/desktop/implementations.nix` maps desktop names to required system module entry points. Each graphical boot target imports one implementation and its optional `hosts/<host>/desktop/<desktop>/default.nix` extension. On the laptop, specialisations that change desktops use `disabledModules` on both inherited paths and import the replacement pair. Only the chosen desktop contributes its Home Manager modules, PAM stack and greeter. Headless hosts import neither path.

Imports of modules under `modules/optional/` and `apps/` use the `optionalImports` helper from `utils/optional_import.nix`. Application modules are optional and may be absent. The helper keeps existing paths and emits a warning while skipping missing paths, so hosts, desktop layers, the Home layer, and applications do not fail when an optional or application module is absent. Do not import optional-layer or application modules directly.

Each desktop layer publishes its `provide.my.compositorCandidates` and `provide.my.loginManagerCandidates`; the definition layer validates the selected values against those sets. Hosts bind logical monitor names to compositor outputs through `provide.my.displayBindings`, which supplies the output selector, exact mode, VRR capability, scale, and rotation.

Desktop-specific Home Manager configuration is mounted by the desktop or compositor layer through `home-manager.sharedModules`. Desktop-independent modules belong in `modules/core.nix` or `modules/home/`. Keeping DMS ecosystem modules out of global wiring prevents leftover `dms.service`, `dsearch.service`, `fcitx5-dms-theme-sync`, and `restoreDesktopConfig` activations after switching desktops.

System modules receive `inputs` through `specialArgs`, so they can reference their own desktop inputs directly.

Two cross-cutting switches stay on the NixOS side and are injected into Home Manager where needed. `my.fileManager.useCustom` defaults to `false`, in which case the shared graphical Home defaults install Dolphin and select it for `inode/directory`; setting it to `true` leaves installation and that association to another configured file manager. The shared graphical Home defaults also install Kate and select it for `text/*` and for text, configuration, and source file types whose canonical MIME type belongs to `application/*`; `text/html` is explicitly overridden to Google Chrome. `my.wine.enableFishOverrides` defaults to `false`; when enabled alongside `modules/optional/wine.nix`, it installs a system-wide Fish fragment that repeats `WINEDLLOVERRIDES=winealsa.drv=d`. The laptop enables it because its login shell is Fish.

`modules/home/defaults/xdg.nix` owns the graphical `xdg.mimeApps` defaults for Dolphin, Kate, and the Chrome HTML exception, as well as the XDG user directories. `file-manager.nix` and `text-editor.nix` only install their packages; headless users keep MIME management disabled. URL handlers belong to the graphical application modules: `apps/google-chrome.nix` handles `http`, `https`, `about`, and `unknown`, while `apps/opencode-desktop.nix` installs OpenCode Desktop and handles `opencode` links. The OpenCode CLI remains in the user's package list, including in headless mode.

`modules/desktop/dms/` and `modules/desktop/noctalia/` both import `modules/optional/xembed-sni-proxy.nix`. The proxy bridges legacy XEmbed tray icons into StatusNotifierItem. It belongs to those desktop layers because they lack an XEmbed tray host; KDE Plasma does not need it.

## Users, locales, and headless hosts

`my.userlist` defaults to `[ ]`, which normalizes to `[ my.username ]`. A non-empty list must contain the owner and must not contain `root`. Every managed user belongs to the fixed `users` group and receives an independent Home Manager profile. `my.admins` lists users in `wheel` and defaults to `[ my.username ]`. `my.inputAccessUsers` lists users granted `input` and `uinput` on graphical hosts and also defaults to `[ my.username ]`. Both permission lists must include `my.username` and contain only entries from the normalized `my.userlist`. `my.passwordlessSudo` remains owner-only; additional admins use the normal `wheel` sudo path. On graphical hosts only the owner joins `video` and `render` by default; other users may request additional groups through explicit NixOS `users.users.<name>.extraGroups` declarations. Headless hosts grant no `input`, `video`, `render`, or `uinput` groups. All managed users join `networkmanager` by default.

`my.hostname` must be one lowercase DNS label of at most 63 characters, not starting or ending with a hyphen and not `localhost`. `my.username` and every `my.userlist` entry must be 1 to 32 lowercase letters, digits, underscores, or hyphens, not starting with a digit or hyphen; `root` is rejected.

`my.locale` defaults to `en_US.UTF-8`. `my.timeZone` uses an explicit value first, then `Asia/Shanghai` when the locale is `zh_CN.UTF-8`, and otherwise leaves the system default unchanged.

`my.noDisplay = true` skips desktop imports, graphical Home Manager modules, input methods, graphical packages, and display-specific evaluations. Architecture tests verify that graphical option values are not forced in this mode.

`my.displayProtocol` defaults to `auto`. The configured compositors share one protocol declaration through `provide.my.compositorDisplayProtocol`, while the login manager declares its own. A host may require `wayland` or `x11`; both sublayers must then match. Unknown protocols are allowed only with `auto` and produce a warning.

## Display policy and output bindings

`provide.my.displayBindings` is keyed by stable logical monitor names. Each graphical host supplies the physical or virtual output selector, exact mode including refresh rate, VRR capability, optional `scale`, and `transform`. A null scale falls back to `my.displayScale`; transform is a counter-clockwise rotation in `0`, `90`, `180`, or `270` degrees. Noctalia's Niri and Umbriel layers read this single mapping and generate `niri/outputs.kdl` and `umbriel/outputs.toml` for Home Manager.

The binding does not model output position, primary selection, mirroring, or flipped transforms. Pixel clocks, GPU selection, and other host-only hardware parameters remain in host configuration.

`provide.my.x11Monitor` names the binding whose effective scale sets the session-wide `Xft.dpi`. When it is null, `modules/core.nix` falls back to `my.displayScale`. X11 has only one DPI resource, so this is an explicit reference choice rather than per-window scaling; monitors with other scales still use their own compositor scale.

## Applications and resources

Shared desktop-independent Home Manager applications include `apps/home-packages.nix`, `apps/ltrace.nix`, and `apps/nixos-rebuild-nom.nix`. The mooling user imports `apps/nvchad/default.nix` even in headless mode. The same user's graphical application modules on x86 include `apps/codex-desktop/default.nix`, `apps/ely-office/default.nix`, `apps/wps-office.nix`, `apps/krecorder.nix`, `apps/element-desktop.nix`, `apps/google-chrome.nix`, `apps/opencode-desktop.nix`, `apps/qq/default.nix`, and `apps/wechat.nix`; they are not imported in headless mode. The WPS module imports the X11 update-dialog guard, so the guard is installed only with WPS. Host-level modules include `apps/firefox.nix` and `apps/clash-nyanpasu/default.nix`. Shared formatting and personal selection that do not need a separate package definition remain in `apps/home-packages.nix` and `modules/home/<username>/packages.nix`. Base tools such as python3, gcc, and pulseaudio are owned by `modules/system/packages.nix` and are not repeated in the shared Home package list.

All graphical hosts load `apps/clash-nyanpasu/default.nix` through `optionalImports`. Nightly and `elaina-nyanpasu-service` use the `nix-packages` input of each platform. Only `my.username` joins `nyanpasu`: the service can run user-supplied cores as root. TUN uses loose reverse path filtering. With the service enabled, the laptop bypasses TUN for local UPnP and SSDP, VMware for DDNS IPv6, and the tablet has no bypass. Subscription data and client preferences stay outside the repository.

Package selection is separate from input declaration. The x86 hosts retain Codex, Claude Code, WPS, Ely Office, Zen Browser and other x86 selections. The tablet omits these, even where a shared input exists. Both platforms install `pi`, OpenCode and the DeepSeek Harness CLI. Graphical sessions also install DeepSeek Harness Desktop and pin `deepseek-harness` in Noctalia.

The final boundary between shared applications, personal package lists, and user modules is still being refined. New application packaging and upstream-specific overrides belong in `apps/`; simple personal package selection may remain in `modules/home/<username>/packages.nix`.

Noctalia payloads are stored under `assets/noctalia/`: Kitty palette, Neovim palette, and GTK glass stylesheets. External WPS guard code is stored at `scripts/optional/wps-update-dialog/guard.py`.

## Fonts, wallpapers, and avatar

Fonts use two levels: system `fonts.packages` for greeters, and user `home.packages` for fontconfig and applications.

Wallpapers are copied by `modules/home/defaults/theme.nix` into `~/.local/share/wallpapers/`. The avatar installed from `assets/<username>/` is exposed as `~/.face`.

The Git SSH signing configuration uses `~/.config/git/allowed_signers`, installed from `assets/mooling/allowed_signers` for the current personal profile.

## NvChad and terminal configuration

Shared SSH client host settings are in `modules/home/defaults/ssh-hosts.nix`, imported by `modules/home/defaults/ssh.nix`, which retains agent and keyring integration. GitHub uses the port 443 endpoint and `~/.ssh/key_<hostname>` by default; a host-specific user module may override a setting, as VMware does for `IdentityFile` with `lib.mkForce`.

NixOS enables Fish. The Home Manager SSH module supplies a Fish startup snippet that selects the user agent when `SSH_AUTH_SOCK` is empty, including SSH logins without forwarding. The keyring loader uses the same `services.ssh-agent.socket` setting. Enroll each key once with `ssh-keyring-store key_<hostname>` while the login keyring is unlocked.

`nix4nvchad` packages Neovim and its runtime dependencies. `nvchad-starter` follows `github:Mooling0602/NvCfg`. This repository keeps only `programs.nvchad.enable` and `extraPackages` in `apps/nvchad/default.nix`.

NvCfg declares the base theme in `lua/chadrc.lua` and lets the XDG portal color scheme choose between light and dark variants. Noctalia's `nvim-palette` user template writes the current `surface` role to `~/.local/state/nvim/desktop-palette.lua`. NvCfg reloads that file on `SIGUSR1`.

`programs.nvchad.backup = false` because nix4nvchad copies the store configuration into `~/.config/nvim` on every activation. Enabling backups created one timestamped directory per rebuild, once reaching 110 directories.

Desktop-independent terminal programs, fonts, and preferences live in `modules/home/defaults/terminal.nix`. Theme files and imports belong to each desktop layer.

## DMS with Niri

`modules/desktop/dms/compositor/niri/home.nix` imports niri-flake's config-only `homeModules.config` and DMS's `homeModules.niri`. Home Manager owns the standard `~/.config/niri/config.kdl` entry and the generated `hm.kdl` base. `programs.niri.settings` declares the keyboard layout, cursor, Fcitx and Quickshell rules, `xrdb` startup hook, and emergency `Mod+Shift+Space` InputCapture release. `binds.nix` supplies the rest of the shortcuts independently of the backup snapshots. `Mod+T` uses `xdg-terminal-exec`; the region recording and annotation bindings follow the optional screen recorder module.

The entry includes `hm.kdl` first, then ten optional `dms/*.kdl` fragments. DMS can still write its own bindings, input, output, layout, window rules and appearance without modifying the base. Neither a missing nor an empty `dms/binds.kdl` removes the defaults. The upstream static key set and startup spawn are disabled. Enabling `layout.border.enable` makes DMS append its border fix after the includes. The explicit `filesToInclude` adds `input`, which the upstream list omits. See `MAINTENANCE.md` for the workaround and removal condition.

DMS uses the Nixpkgs Niri 26.04 package installed by the NixOS module. The Home Manager Niri package is pinned to the same `config.programs.niri.package` through `home-manager.extraSpecialArgs.dmsNiriPackage`, because niri-flake's own Niri 25.08 default cannot evaluate with this nixpkgs. `homeModules.niri` is not imported, since this desktop already owns its portal and keyring setup.

`modules/desktop/dms/theme.nix` feeds `theme-defaults/settings.json` to `programs.dank-material-shell.settings`. Home Manager owns the read-only `~/.config/dms/settings.json`. The laptop adds `updaterUpgradeInWindow` in its DMS host extension. DMS loads `config.d/*.json` afterward in lexical order. Review and archive the former writable `00-nixos.json` outside that directory before migration. Activation does not delete drop-ins. Use `dms ipc call settings dump` to review in-memory settings before persisting selected keys in the repository.

Leave `programs.dank-material-shell.session` unset. The `seedDmsSession` activation step creates a missing `$XDG_STATE_HOME/dms/session.json` with dark mode, both shared wallpapers and, where supported by the host coordinates, sunrise and sunset scheduling without IP location. The only repair for existing state fills a missing coordinate pair in an already enabled non-IP location schedule. DMS persists subsequent changes. The main settings disable `syncModeWithPortal` so an unset portal color scheme does not switch a new session to light mode.

On `mooling-laptop`, `compositor-gpu.nix` supplies `laptopCompositorRenderDevice` to the DMS host extension. Each DMS specialisation writes its own `debug.render-drm-device` in `hm.kdl`. The packaged Niri service uses `niri --session` with no command override or `NIRI_CONFIG`. `tests/dms-niri.nix` checks both real DMS specialisations.

DMS runs through systemd with `programs.dank-material-shell.systemd.enable = true`. It does not use `niri.enableSpawn`, so a crash is restarted by the user service manager.

The configuration originally ran DMS's snapshot restore activation, but the refactor removed that module. Snapshots under `user_profiles/mooling/desktop-config/` remain for backup and review; they are not restored automatically. Regenerating a DMS snapshot interactively uses `printf "1\n1-3\n1\ny\n" | DMS_PRIVESC=sudo dms setup`; versioning a snapshot copies the changed files from `~/.config/niri/`, `~/.config/dms/`, and `~/.local/state/dms/` back into `user_profiles/mooling/desktop-config/` and reviews the Git diff.

The Qt theme variables `QT_QPA_PLATFORMTHEME=qt5ct` and `QT_QPA_PLATFORMTHEME_QT6=qt6ct`, together with `QT_WAYLAND_DECORATION=ssd` and `QT_WAYLAND_DISABLE_WINDOWDECORATION=1`, are declared through systemd user session variables so applications started by Niri and DMS receive the same environment.

DMS writes icons and palette settings to the regular `qt6ct/qt6ct.conf` under the XDG config directory. Both UI modules import `modules/desktop/qt6ct-handoff.nix`. Before Noctalia links its declared `qt.qt6ctSettings`, the module moves the writable file to `qt6ct.conf.writable` in the same directory. After link cleanup, DMS activation keeps any existing file, otherwise restores the saved copy. If neither path exists, it creates a writable file selecting `$XDG_DATA_HOME/color-schemes/DankMatugen.colors`. This handoff does not use `qt6ct.conf.backup`.

## Noctalia desktop layer

On `mooling-laptop`, both Noctalia sessions follow the boot entry's GPU. Only this laptop overrides Umbriel's wlroots dependency. Both Noctalia entries use the same patched Umbriel, but only NVIDIA mode enables CPU copy. The shared layer validates the configuration with each host's `programs.umbriel.package`. The Intel internal panel and NVIDIA PRIME application offload remain configured independently of this selection.

`modules/desktop/noctalia/` provides Noctalia v5 from Nixpkgs; the x86 pin is 5.8.0. It is the C++ v5 shell, rather than the Quickshell v4 shell. The defaults are Umbriel and Noctalia Greeter. All three hosts currently select Noctalia. The laptop compiles only the matching PAM helper from the same source; the shell itself comes from the binary cache.

`provide.my.compositorCandidates` describes desktop capabilities. `my.compositors` selects the sessions to configure, normally just `my.defaultCompositor` (legacy alias `my.compositor`). The laptop enables both Umbriel and Niri on each GPU. VMware keeps Niri with Dux and the tablet keeps Umbriel. NixOS registers the native sessions. `services.displayManager.defaultSession` follows the configured default, overriding the Niri module's preference. Noctalia Greeter also receives that selection on its command line. F3 selects a different session without changing the boot profile. Dux needs Niri for its own display even when only Umbriel is configured for login.

Home Manager installs both standard compositor configurations and palette templates when both sessions are selected. A single Noctalia service follows `graphical-session.target`. The native launchers manage the user environment and tear down that target at logout. These are alternative sessions for the same user, not concurrent sessions. `xdg-portals.nix` supplies shared preferences in the fallback and each desktop file. The active `XDG_CURRENT_DESKTOP` selects the complete portal file. GNOME and `niri-input` backends require a running Niri service, and the Umbriel backend requires Umbriel. `Requisite` does not start the other compositor. GPU variables remain local to the Umbriel unit, and Niri reads its render node from `host.kdl`.

Noctalia reads `~/.config/noctalia/*.toml` first and the GUI-managed `~/.local/state/noctalia/settings.toml` last, so runtime settings override declared defaults. Shared settings live in `modules/desktop/noctalia/shell.nix`; automatic theme handling lives in `theme-auto.nix`.

- The avatar path is `~/.face`, and Noctalia also publishes it through AccountsService.
- Wallpapers are discovered in `~/.local/share/wallpapers/`. The declared default is the dark wallpaper seed; `theme-auto.nix` selects the image after resolving the active mode.
- Palette generation uses `source = "wallpaper"` and `wallpaper_scheme = "m3-content"`. A fixed palette can use `source = "builtin"`.
- Both solar coordinates enable `theme.mode = "auto"`. Without both coordinates the fallback is dark.
- Built-in templates enable Alacritty, btop, Ghostty, GTK 3, GTK 4, KColorScheme, and Qt. Custom templates provide Kitty colors, Niri colors, Umbriel colors, and the Neovim palette. Community templates include fcitx5, fzf, starship, and zed.
- The community `zed` template renders `~/.config/zed/themes/noctalia.json`. `modules/desktop/noctalia/zed.nix` selects `Noctalia Light` and `Noctalia Dark` with `theme.mode = "system"`, so Zed follows system appearance changes and reloads regenerated theme files. The shared `ide.nix` keeps fonts and other editor preferences; Home Manager merges both modules into the same `programs.zed-editor.userSettings`.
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

The shared config is validated at build time with the same Umbriel package used at runtime, with the generated output file staged alongside it. Both validated files are passed to Home Manager through `extraSpecialArgs` and installed under `~/.config/umbriel/`. `tests/noctalia-sessions.nix` additionally stages the laptop's actual host files, validates both configurations before and after rendering their palettes, and checks greeter discovery using Nixpkgs Niri. The laptop's development Niri package still needs a full build and login test.

Noctalia renders Umbriel colors through a custom `user.umbriel-colors` template instead of the upstream built-in template, writing `~/.config/umbriel/noctalia.toml`. The Nixpkgs NixOS module uses the compositor and portal from the `umbriel` input in `modules/desktop/noctalia/input.nix` by default. Hosts using that pair enable the Noctalia Cachix cache. The laptop uses patched Nixpkgs Umbriel and the Nixpkgs portal instead. The Umbriel session routes ScreenCast, Screenshot, InputCapture, and GlobalShortcuts to `xdg-desktop-portal-umbriel`. Only the Niri session uses `niri-input` and its escape binding.

## XEmbed tray proxy

`modules/optional/xembed-sni-proxy.nix` runs `xembedsniproxy` for the DMS and Noctalia Home Manager modules. `modules/optional/xembed-sni-proxy/package.nix` builds only the proxy from the pinned Plasma Workspace source. The adjacent `CMakeLists.txt` uses the upstream proxy subdirectory without installing Plasma's startup files. This keeps the XEmbed patch out of `kdePackages.plasma-workspace`, which also supplies Dolphin's application menu.

The upstream 32x32 override-redirect XEmbed container is hidden with `_NET_WM_WINDOW_OPACITY=0`. Compositors that do not apply that property to unmanaged XWayland surfaces show a black square. `patches/plasma-workspace-xembed-sni-proxy-bounding-shape.patch` clears the container's X11 bounding shape while keeping the window mapped for compositing and click handling. Details and removal conditions are in [MAINTENANCE.md](MAINTENANCE.md).

## Time zone, desktop environment, and display boundaries

Input methods and keyboard layouts belong to the system layer. Physical display parameters belong to the host or desktop layer. Host layers combine per-monitor scale, rotation, output selector, exact mode, and VRR capability in `provide.my.displayBindings`; `my.displayScale` remains the fallback for a null scale. `provide.my.x11Monitor` chooses which binding's effective scale supplies the session-wide X11 `Xft.dpi`. Pixel clocks, GPU selection, and other host-only parameters remain in host configuration. Noctalia's Niri and Umbriel compositors consume the bindings and generate their output files. Runtime state written by graphical settings is outside declarative configuration.

## Historical fixes

The following fixes are already part of the configuration and are recorded here so they are not undone accidentally.

| Problem | Resolution |
|---|---|
| Repeated `config.kdl` conflicts | Home Manager owns the DMS Niri entry config; DMS owns its writable included fragments. |
| DMS GUI changes do not persist | Main settings are declarative. Check old drop-ins for overrides and keep session state writable. |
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
