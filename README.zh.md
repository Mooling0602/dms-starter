# NixOS Configuration: dms-starter

简体中文 | [English](README.md)

一份可组合的 NixOS Flake 配置模板，支持多用户、多主机、可选择的桌面层和可组合的可选模块。

## 支持的桌面层

- [DankMaterialShell](https://danklinux.com/) 加 Niri 已完成并持续维护。
- [Noctalia](https://noctalia.dev/) v5 支持 Umbriel 和 Niri 合成器，当前三台主机都选择该层。
- [KDE Plasma](https://wiki.nixos.cn/wiki/KDE) 仍在开发中。

## 平台入口

以下命令均在仓库根目录运行。两个 flake 共享模块，但独立解析输入，各有一份生成的 `flake.nix` 和自己的 `flake.lock`。

| 系统 | Flake | 主机 |
| --- | --- | --- |
| `x86_64-linux` | `.` | `mooling-laptop`、`vmware` |
| `aarch64-linux` | `.?dir=platforms/aarch64-linux` | `mooling-mipad5` |

无论是否使用 Git，都从仓库根目录用带引号的 `?dir=` 引用平板入口，让它能读取共享文件。以下命令只求值，不更新锁文件：

```sh
nix eval --no-update-lock-file .#nixosConfigurations.mooling-laptop.config.system.build.toplevel.drvPath
nix eval --no-update-lock-file '.?dir=platforms/aarch64-linux#nixosConfigurations.mooling-mipad5.config.system.build.toplevel.drvPath'
```

也可以用 `./eval-check.sh mooling-mipad5` 按主机名自动选择入口。运行 `nix eval --impure --json --file tests/platforms-eval.nix` 核对主机归属、平台输入和关键平板服务。暂存改动后，可运行 `python3 tests/platform-isolation.py`，在临时副本中离线验证生成与锁修复不会改动另一平台。

## 主机身份与选择

`flake-file.nix` 枚举 `hosts/` 下的目录，只选取 `meta.nix` 中的 `system` 与目标平台相符的主机，例如 `{ system = "aarch64-linux"; }`。每台主机声明自己的身份和静态模块选择：

```nix
# hosts/<hostname>/default.nix
{ config, hostname, lib, ... }:

let
  noDisplay = false;
in
{
  my.username = "user";
  my.hostname = hostname;
  my.locale = "en_US.UTF-8";
  my.noDisplay = noDisplay;
  my.displayScale = 1.0;

  imports = [
    /* 系统、Home 与主机模块 */
  ] ++ lib.optionals (!noDisplay) [
    (import ../../modules/desktop/selection.nix {
      my.desktop = "noctalia";
      my.multipleDesktops = false;
    })
  ];

  networking.hostName = config.my.hostname;
}
```

`imports` 的求值早于 `config`。在传给[桌面选择器](modules/desktop/selection.nix)的声明中设置 `my.desktop`，不要在后续模块中覆盖。选择器导入已注册的实现以及存在的主机扩展。无显示模式下两者均不加载。层边界和选项规则见 [ARCHITECTURE.zh.md](ARCHITECTURE.zh.md)。

## 输入与目录结构

`input.nix` 片段放在所属应用、桌面或主机目录中。根目录的 `inputs.nix` 合并共享声明与 `platforms/<system>/inputs.nix` 列出的附加片段。两个入口共用 `flake-file.nix` 和 `outputs.nix`。不要手工编辑 [flake-file](https://github.com/denful/flake-file) 生成的字面量输入。

改动输入或元数据后，先暂存源文件，再重新生成受影响的入口。改动共享声明时两个入口都要重新生成。每条命令只写入对应的 `flake.nix`，请检查并暂存生成结果。锁定与检查流程见 [MAINTENANCE.zh.md](MAINTENANCE.zh.md)。

```sh
nix run .#write-flake
nix run '.?dir=platforms/aarch64-linux#write-flake'
```

主要目录：

- `hosts/<hostname>/`：机器相关的硬件、身份和模块选择。
- `definition/`：顶层定义层，选项校验位于 `definition/tests/`。
- `modules/system/`：系统级模块。
- `modules/home/`：桌面无关的 Home Manager 集成、共享默认值和个人模块。
- `modules/desktop/<name>/`：桌面、合成器和登录管理器层，以及按需存在的桌面目录内 `input.nix` 片段。
- `modules/optional/`：由导入方决定作用范围的可选功能模块。
- `apps/`：应用打包和配置，包括应用目录内的 `input.nix` 片段。
- `assets/`：共享与个人资源。
- `scripts/`：运维和可选模块脚本。
- `overlays/`：Nixpkgs overlay。
- `patches/`：源码补丁。
- `user_profiles/`：运行时配置快照。
- `tests/`：针对组装后的配置和跨层行为的离线求值检查。

## 桌面层

桌面层拥有自己的合成器和登录管理器子层。选中的桌面实现会断言 `my.desktopLayer` 与所在目录一致，并设置 `provide.my.desktopImplementationLoaded`。

桌面专属的 Home Manager 模块由当前桌面层通过 `home-manager.sharedModules` 挂载。桌面无关的模块放在 Home 层。这样可以避免切换桌面后残留其他桌面的服务和激活步骤。

`my.multipleDesktops` 默认为 `true`。`my.enabledDesktopLists` 至少列出两个不重复的桌面名，并包含 `my.desktop`。调整列表顺序不会改变基础桌面。显式设置 `my.multipleDesktops = false` 后，忽略列表，只构建 `my.desktop`。此开关不改变 `my.compositors` 和登录时的会话选择。

[笔记本配置](hosts/mooling-laptop/desktop/default.nix)默认构建[四个启动项](hosts/mooling-laptop/desktop/README.zh.md)，单桌面模式保留两个显卡选项。VMware 和平板显式选择单桌面，每个世代只有一个 NixOS 启动目标。

### Noctalia

`modules/desktop/noctalia/` 支持：

- `my.defaultCompositor`：`umbriel`（默认）或 `niri`，保留 `my.compositor` 作为别名。
- `my.compositors`：可登录的会话列表，通常只有默认会话。笔记本在两种显卡下都启用 `[ "umbriel" "niri" ]`。在 Noctalia Greeter 中按 F3 选会话，无需重新构建或切换显卡。
- `my.loginManager`：`noctalia-greeter`（默认）或 `dux-greeter`。

Noctalia 的硬件相关覆盖放在 `hosts/<host>/desktop/noctalia/`。同时声明两个 `my.solarLocation` 坐标后，主题会按日出日落切换；未声明时默认深色。Noctalia 运行时设置可以覆盖声明的默认值。

### DankMaterialShell 加 Niri

Home Manager 生成 `~/.config/niri/config.kdl` 入口和 `hm.kdl` 基础配置，后者包含笔记本所选的渲染设备。Niri 直接使用标准配置路径。DMS 以 systemd 用户服务运行，在 Niri 目录中只管理可选的 `~/.config/niri/dms/*.kdl` 片段。

即使 `dms/binds.kdl` 为空，`modules/desktop/dms/compositor/niri/binds.nix` 声明的默认快捷键仍然可用。`Mod+Space` 打开启动器，`Mod+T` 打开默认终端，`Mod+D` 进入概览，`Mod+Alt+L` 锁屏，`Mod+Shift+Slash` 显示快捷键。`Mod+Shift+Space` 紧急释放输入捕获。启用录屏模块后，`Mod+Shift+X` 用于选区截图并标注，`Mod+Alt+G` 用于开始或停止选区录屏。

Home Manager 根据 `modules/desktop/dms/theme-defaults/settings.json` 和主机设置生成只读的 `~/.config/dms/settings.json`。要保留图形界面中的修改，请在 DMS 运行时查看 `dms ipc call settings dump` 的输出，将需要的设置项写入仓库。壁纸和深浅模式单独保存在 `~/.local/state/dms/session.json` 中，仅在该文件不存在时初始化。

当 `my.solarLocation` 的两个坐标均有效且非零时，新的 DMS 会话按日出日落切换深浅主题，不使用 IP 定位。对于已有会话，只有已启用按位置切换、未使用 IP 定位且两个坐标均缺失时，激活过程才会补入主机位置。后续调整仍由 DMS 保存，包括手动位置和定时计划。

已有安装首次激活前，请备份旧设置并检查 `~/.config/dms/config.d/*.json`。保留个性化修改后，将旧的 `00-nixos.json` 移出 `config.d`。DMS 在主设置之后加载这些文件，即使旧副本没有改动，也可能覆盖今后的更新。会话文件保留在原位。

两个桌面都使用 `~/.config/qt6ct/qt6ct.conf`。Noctalia 在链接声明式配置前，将可写文件另存为 `qt6ct.conf.writable`。切回 DMS 时，Home Manager 先移除链接，再还原可写文件。仅当两个路径均不存在时，才创建指向 `DankMatugen.colors` 的可写配置。此过程不使用已有的 `.backup` 文件。往返切换时，两个桌面都应使用包含这项改动的新代次。

## 从 Clash Verge 切换到 Clash Nyanpasu

三台主机在图形模式下都会安装 Clash Nyanpasu 夜间版并启动配套的 `elaina-nyanpasu-service`。稳定版与夜间版共用用户目录。已使用稳定版的用户请在切换前退出客户端并备份配置。

只有主机所有者（`my.username`）加入 `nyanpasu` 组。该服务能以 root 身份执行用户数据目录中的内核，因此应将组成员资格视为 root 权限。不适合授予此权限的主机应省略该可选应用的导入。

1. 妥善保存订阅信息。切换系统前，先在 Verge 中关闭 TUN 和系统代理，再退出 Verge。配置不会复制或删除 Verge 的订阅和配置文件。
2. 切换后注销并重新登录以刷新用户组。用 `id -nG` 和 `systemctl status elaina-nyanpasu-service` 检查组和服务状态。不要在图形界面中安装服务。
3. 在 Nyanpasu 中导入订阅并选择 Mihomo，再按需开启服务模式和 TUN。沿用手动代理设置前，先核对监听端口。

## 部署新机器

在 `hosts/<hostname>/` 下添加 `meta.nix`、`default.nix` 和该机器的硬件配置，并在主机配置中声明用户名、桌面选择、引导器及其他设备专属设置。求值前先暂存新增文件。

平板配置不提供初始密码。新装平板时，请在首次启动前单独配置账号登录方式。已有账号无需改密。

两个平台都安装 DeepSeek Harness 命令行工具，图形环境还会在启动器中提供 DeepSeek Harness 桌面版。Codex 仍仅在 x86 上安装。平板独立固定内核和固件版本。`mooling` 缓存为两个平台提供 Nyanpasu 和 DeepSeek Harness 软件包。图形主机为 Axolotl Launcher 启用 `axlmc` 缓存。使用未打补丁的上游 Umbriel 的主机还会启用 `noctalia` 缓存，用于合成器和门户。新的守护进程配置在系统激活后才生效。新增缓存时，为避免首次构建回退到本地编译，请先按[维护说明](MAINTENANCE.zh.md#上游二进制缓存)核对缓存公钥，确认信任维护者后，将相应的 `extra-substituters` 和 `extra-trusted-public-keys` 传给首次构建命令。

## 日常使用

```fish
nixos-rebuild-nom switch --flake .#mooling-laptop
```

`nixos-rebuild-nom` 通过 `nom` 显示构建进度，并保留原始命令的退出状态。

## 垃圾清理

```bash
sudo nix profile wipe-history --older-than 7d --profile /nix/var/nix/profiles/system
sudo nix-collect-garbage --delete-old
nix-collect-garbage --delete-old
sudo nix-store --optimise
```

配置启用了自动 store 优化、每周垃圾清理和 systemd-boot 启动项数量限制。查看当前状态：

```bash
nix profile history --profile /nix/var/nix/profiles/system
sudo bootctl list
df -h / /boot
du -sh /nix/store
```

## 配置边界

- Home Manager 管理 DMS 主设置和 Niri 入口配置，DMS 管理会话状态和可写的 Niri 片段。
- Noctalia 的 Niri 主配置是声明式的，另留可写的 `custom.kdl` 覆盖文件。
- `user_profiles/<username>/desktop-config/` 下的 DMS/Niri 快照用于备份和审查。重构已移除自动恢复。
- NvChad Lua 配置来自 `github:Mooling0602/NvCfg`，本仓库只保留包装和运行时依赖。
- 终端程序和通用偏好位于 `modules/home/defaults/terminal.nix`，桌面专属主题文件位于各桌面层。

## 人脸认证

可以为 PAM 服务启用 [Howdy](https://github.com/boltgolt/howdy)。Noctalia 锁屏服务可以使用人脸认证，登录管理器继续使用密码认证，以便解锁 `oo7` keyring。此功能需要摄像头，普通 RGB 摄像头无法提供可靠的活体检测。

```fish
sudo howdy add mooling
sudo howdy list
sudo howdy remove mooling
```

## 运行时配置快照

```fish
./scripts/backup.sh snapshot mooling
./scripts/backup.sh apply mooling
./scripts/backup.sh apply --force mooling

./scripts/backup.sh niri-custom-snapshot mooling
./scripts/backup.sh niri-custom-apply mooling
```

`snapshot.sh` 更新仓库中的快照。`apply.sh` 在已有 DMS/Niri 配置时要求确认，`--force` 可跳过确认。DMS 快照位于 `user_profiles/<username>/desktop-config/`，Noctalia 可编辑的 Niri 覆盖位于 `user_profiles/<username>/niri-noctalia/`。

## 文档

- [AGENTS.md](AGENTS.md)：编码代理规则。
- [CONTEXT.md](CONTEXT.md)：当前项目事实和设计决策。
- [ARCHITECTURE.zh.md](ARCHITECTURE.zh.md)：目标架构和选项规则。
- [MAINTENANCE.zh.md](MAINTENANCE.zh.md)：临时补丁、上游规避方案和移除条件。

## 参考

- [DankMaterialShell 文档](https://danklinux.com/docs/)
- [Niri 文档](https://github.com/YaLTeR/niri)
- [Noctalia 文档](https://docs.noctalia.dev/)
- [NixOS Wiki](https://nixos.wiki/)
