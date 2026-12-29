# NixOS Configuration: dms-starter

[简体中文](README.zh.md) | English

A modular NixOS Flake configuration template with multiple users, multiple hosts, selectable desktop layers, and composable optional modules.

## Supported desktop layers

- [DankMaterialShell](https://danklinux.com/) with Niri is complete and actively maintained.
- [Noctalia](https://noctalia.dev/) v5 supports the Umbriel and Niri compositors and is selected by both current hosts.
- [KDE Plasma](https://wiki.nixos.cn/wiki/KDE) is still a work in progress.

## Host identity and selection

The outputs function in `flake-file.nix` discovers directories under `hosts/` and carries no concrete username or hostname. Each host owns its identity and static module selection:

```nix
# hosts/<hostname>/default.nix
{ config, hostname, lib, ... }:

let
  desktop = "noctalia";
  noDisplay = false;
  desktopModules = import ../../modules/desktop/implementations.nix;
  hostDesktop = ./desktop/${desktop}/default.nix;
in
{
  my.username = "user";
  my.hostname = hostname;
  my.locale = "en_US.UTF-8";
  my.noDisplay = noDisplay;
  my.desktopLayer = lib.mkIf (!noDisplay) desktop;
  my.displayScale = 1.0;

  imports = [
    /* system, home, and host modules */
  ] ++ lib.optionals (!noDisplay) [ desktopModules.${desktop} ]
    ++ lib.optionals (!noDisplay && builtins.pathExists hostDesktop) [ hostDesktop ];

  networking.hostName = config.my.hostname;
}
```

`imports` is evaluated before `config`, so module paths use static `let` bindings. Desktop implementations are registered in `modules/desktop/implementations.nix`; a host desktop extension is loaded only when its `default.nix` exists. Headless hosts load neither. See [ARCHITECTURE.md](ARCHITECTURE.md) for the layer boundaries and option rules.

Native flakes still require a literal `inputs` attrset in root `flake.nix`, because Nix resolves inputs before evaluating Nix expressions. Root `flake.nix` is generated from the module options in `flake-file.nix` by [flake-file](https://github.com/denful/flake-file); its literal block is a build artifact, not the place to edit declarations. Input ownership stays beside its owner: inputs owned by the application layer, including category-specific package sources and overlays, or by a desktop layer live in an `input.nix` fragment such as `apps/<name>/input.nix` or `modules/desktop/<name>/input.nix`. `inputs.nix` imports those fragments explicitly, and `flake-file.nix` evaluates that merged inventory. Shared infrastructure, the shared compositor source, and general package sources stay in `inputs.nix`. `outputs.nix` evaluates the flake-file module to expose its `write-flake` generator as `packages.x86_64-linux.write-flake` and its freshness check as `checks.x86_64-linux.check-flake-file`, then returns the outputs defined in `flake-file.nix`. After changing flake inputs or metadata, run `nix run .#write-flake`, stage the regenerated `flake.nix`, and run `nix flake lock` when input declarations changed. The `input-declarations` architecture check and `check-flake-file` reject drift. The generator pin and maintenance procedure are recorded in [MAINTENANCE.md](MAINTENANCE.md). The main directories are:

- `hosts/<hostname>/`: machine-specific hardware, identity, and module selection.
- `definition/`: top-level definition layer with its option checks under `definition/tests/`.
- `modules/system/`: system-wide modules.
- `modules/home/`: desktop-independent Home Manager integration, shared defaults, and personal modules.
- `modules/desktop/<name>/`: desktop, compositor, and login-manager layers, with desktop-local `input.nix` fragments where needed.
- `modules/optional/`: composable feature modules with scope chosen by their importers.
- `apps/`: application packaging and configuration, including application-local `input.nix` fragments.
- `assets/`: shared and personal resources.
- `scripts/`: operational and optional-module scripts.
- `overlays/`: Nixpkgs overlays.
- `patches/`: source patches.
- `user_profiles/`: runtime configuration snapshots.
- `tests/`: offline evaluation checks for assembled configurations and cross-layer behavior.

## Desktop layers

A desktop layer owns its compositor and login-manager sublayers. The selected desktop implementation asserts that `my.desktopLayer` matches its directory and sets `provide.my.desktopImplementationLoaded`.

Desktop-specific Home Manager modules are mounted by the selected desktop layer through `home-manager.sharedModules`. Desktop-independent modules belong in the Home layer. This prevents services and activation steps from another desktop remaining active after a switch.

### Noctalia

`modules/desktop/noctalia/` supports:

- `my.compositor`: `umbriel` (default) or `niri`.
- `my.loginManager`: `noctalia-greeter` (default) or `dux-greeter`.

A host using Noctalia sets `desktop = "noctalia"` and places hardware-specific overrides under `hosts/<host>/desktop/noctalia/`. With both `my.solarLocation` coordinates declared, the theme follows sunrise and sunset; without them it defaults to dark. Noctalia runtime settings can override declared defaults.

### DankMaterialShell with Niri

Home Manager declares DMS's Niri entry configuration at `~/.config/niri/config.kdl` and the generated `hm.kdl`. DMS generates and owns the included `~/.config/niri/dms/*.kdl` fragments. Initial DMS theme, font, icon, and wallpaper state is seeded as writable files under `~/.config/dms/config.d/` and `~/.local/state/dms/`, so the settings window can change it afterward. DMS runs as a systemd user service.

## Switching from Clash Verge to Clash Nyanpasu

Both graphical hosts install Clash Nyanpasu Nightly and start the matching `elaina-nyanpasu-service`. The stable and nightly clients share user directories. If you already use the stable client, quit it and back up your configuration before switching.

Only the host owner (`my.username`) joins `nyanpasu`. Treat membership as root access: the service can execute cores from the user's data directory. Omit the optional app import on hosts where this is not appropriate.

1. Save your subscription details privately. Disable TUN and the system proxy in Verge, then quit Verge before switching systems. This configuration does not copy or delete Verge profiles.
2. After switching, log out and back in to refresh group membership. Check `id -nG` and `systemctl status elaina-nyanpasu-service`. Do not install the service from the GUI.
3. Import your subscriptions in Nyanpasu, select Mihomo, then enable service mode and TUN as needed. Check the listening port before reusing any manual proxy settings.

## Deploying a new machine

Add a directory under `hosts/<hostname>/` with `default.nix` and the machine's hardware configuration. Declare the username, desktop choice, boot loader, and other device-specific settings in the host configuration. `flake-file.nix` discovers host directories automatically.

DeepSeek Harness uses the `mooling` Cachix cache for its Git CLI and desktop packages. Graphical hosts enable `axlmc` for Axolotl Launcher. Hosts using unpatched upstream Umbriel also enable `noctalia` for the compositor and portal. Each input retains its own Nixpkgs pin. New daemon settings only take effect after activation. To avoid a local build when adding a cache, review the keys in [the maintenance guide](MAINTENANCE.md#upstream-binary-caches) and pass the relevant `extra-substituters` and `extra-trusted-public-keys` to the initial build if you trust the operators.

## Daily use

```fish
cd ~/nixos-config
nixos-rebuild-nom switch --flake ~/nixos-config#mooling-laptop
```

`nixos-rebuild-nom` shows build progress with `nom` and preserves the original command's exit status.

## Garbage collection

```bash
sudo nix profile wipe-history --older-than 7d --profile /nix/var/nix/profiles/system
sudo nix-collect-garbage --delete-old
nix-collect-garbage --delete-old
sudo nix-store --optimise
```

The configuration enables automatic store optimisation, weekly garbage collection, and a systemd-boot entry limit. Check the current state with:

```bash
nix profile history --profile /nix/var/nix/profiles/system
sudo bootctl list
df -h / /boot
du -sh /nix/store
```

## Configuration boundaries

- DMS's Niri entry configuration is declared by Home Manager, while DMS-owned fragments and seeded settings remain writable.
- Noctalia's Niri configuration is declarative, with a separate writable `custom.kdl` overlay.
- DMS/Niri snapshots under `user_profiles/<username>/desktop-config/` are for backup and review. Automatic restoration was removed by the refactor.
- NvChad Lua configuration comes from `github:Mooling0602/NvCfg`; this repository keeps the wrapper and runtime dependencies.
- Terminal programs and common preferences live in `modules/home/defaults/terminal.nix`. Desktop-specific theme files live in each desktop layer.

## Face authentication

[Howdy](https://github.com/boltgolt/howdy) can be enabled for PAM services. The Noctalia lock service can use it while the login manager keeps password authentication so the `oo7` keyring can unlock. A camera is required, and ordinary RGB cameras do not provide reliable liveness detection.

```fish
sudo howdy add mooling
sudo howdy list
sudo howdy remove mooling
```

## Runtime configuration snapshots

```fish
./scripts/backup.sh snapshot mooling
./scripts/backup.sh apply mooling
./scripts/backup.sh apply --force mooling

./scripts/backup.sh niri-custom-snapshot mooling
./scripts/backup.sh niri-custom-apply mooling
```

`snapshot.sh` updates the repository snapshot. `apply.sh` asks for confirmation when DMS/Niri configuration already exists, and `--force` skips that confirmation. DMS snapshots live under `user_profiles/<username>/desktop-config/`; Noctalia's editable Niri overlay lives under `user_profiles/<username>/niri-noctalia/`.

## Documentation

- [AGENTS.md](AGENTS.md): coding-agent rules.
- [CONTEXT.md](CONTEXT.md): current project facts and design decisions.
- [ARCHITECTURE.md](ARCHITECTURE.md): target architecture and option rules.
- [MAINTENANCE.md](MAINTENANCE.md): temporary patches, upstream workarounds, and removal conditions.

## References

- [DankMaterialShell documentation](https://danklinux.com/docs/)
- [Niri documentation](https://github.com/YaLTeR/niri)
- [Noctalia documentation](https://docs.noctalia.dev/)
- [NixOS Wiki](https://nixos.wiki/)
