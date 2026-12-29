# NixOS Configuration: dms-starter

简体中文 | [English](README.md)

一份可组合的 NixOS Flake 配置模板，支持多用户、多主机、可选择的桌面层和可组合的可选模块。

## 支持的桌面层

- [DankMaterialShell](https://danklinux.com/) 加 Niri 已完成并持续维护。
- [Noctalia](https://noctalia.dev/) v5 支持 Umbriel 和 Niri 合成器，当前两个主机都选择该层。
- [KDE Plasma](https://wiki.nixos.cn/wiki/KDE) 仍在开发中。

## 主机身份与选择

`flake-file.nix` 的输出函数通过枚举 `hosts/` 下的目录发现主机，不包含具体用户名或主机名。每台主机声明自己的身份和静态模块选择：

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
    /* 系统、Home 与主机模块 */
  ] ++ lib.optionals (!noDisplay) [ desktopModules.${desktop} ]
    ++ lib.optionals (!noDisplay && builtins.pathExists hostDesktop) [ hostDesktop ];

  networking.hostName = config.my.hostname;
}
```

`imports` 的求值早于 `config`，因此模块路径使用静态 `let` 绑定。桌面实现在 `modules/desktop/implementations.nix` 注册；主机桌面扩展仅在其 `default.nix` 存在时加载。无显示模式下两者均不加载。层边界和选项规则见 [ARCHITECTURE.zh.md](ARCHITECTURE.zh.md)。

原生 flakes 仍然要求在根目录 `flake.nix` 中写出字面量 `inputs` attrset，因为 Nix 会在求值 Nix 表达式之前解析输入。根目录 `flake.nix` 由 [flake-file](https://github.com/denful/flake-file) 根据 `flake-file.nix` 的模块选项生成，其中的字面量块是生成产物，不是手工编辑声明的位置。输入归属仍然就近声明：应用层拥有的输入（包括类别专属软件源与 overlay）以及桌面层专属输入，放在所有者旁的 `input.nix` 片段中，例如 `apps/<name>/input.nix` 或 `modules/desktop/<name>/input.nix`。`inputs.nix` 显式导入并合并这些片段，`flake-file.nix` 求值这份合并后的清单。共享基础设施、共享合成器软件源与通用软件源保留在 `inputs.nix`。`outputs.nix` 对 flake-file 模块求值，将 `write-flake` 生成器暴露为 `packages.x86_64-linux.write-flake`，将生成文件校验暴露为 `checks.x86_64-linux.check-flake-file`，随后返回 `flake-file.nix` 定义的输出。更改 flake 输入或 flake 元数据后，运行 `nix run .#write-flake`、暂存重新生成的 `flake.nix`，并在输入声明发生变化时运行 `nix flake lock`。`input-declarations` 架构检查与 `check-flake-file` 都会拒绝漂移。生成器版本与维护流程记录在 [MAINTENANCE.zh.md](MAINTENANCE.zh.md)。主要目录：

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

### Noctalia

`modules/desktop/noctalia/` 支持：

- `my.compositor`：`umbriel`（默认）或 `niri`。
- `my.loginManager`：`noctalia-greeter`（默认）或 `dux-greeter`。

使用 Noctalia 的主机设置 `desktop = "noctalia"`，并把硬件相关覆盖放在 `hosts/<host>/desktop/noctalia/`。同时声明两个 `my.solarLocation` 坐标后，主题会按日出日落切换；未声明时默认深色。Noctalia 运行时设置可以覆盖声明的默认值。

### DankMaterialShell 加 Niri

Home Manager 声明 DMS 的 Niri 入口配置 `~/.config/niri/config.kdl` 和生成的 `hm.kdl`。DMS 生成并维护其中包含的 `~/.config/niri/dms/*.kdl` 片段。DMS 的初始主题、字体、图标和壁纸状态以可写文件形式写入 `~/.config/dms/config.d/` 和 `~/.local/state/dms/`，之后可在设置窗口中修改。DMS 以 systemd 用户服务运行。

## 从 Clash Verge 切换到 Clash Nyanpasu

两台主机在图形模式下都会安装 Clash Nyanpasu 夜间版并启动配套的 `elaina-nyanpasu-service`。稳定版与夜间版共用用户目录。已使用稳定版的用户请在切换前退出客户端并备份配置。

只有主机所有者（`my.username`）加入 `nyanpasu` 组。该服务能以 root 身份执行用户数据目录中的内核，因此应将组成员资格视为 root 权限。不适合授予此权限的主机应省略该可选应用的导入。

1. 妥善保存订阅信息。切换系统前，先在 Verge 中关闭 TUN 和系统代理，再退出 Verge。配置不会复制或删除 Verge 的订阅和配置文件。
2. 切换后注销并重新登录以刷新用户组。用 `id -nG` 和 `systemctl status elaina-nyanpasu-service` 检查组和服务状态。不要在图形界面中安装服务。
3. 在 Nyanpasu 中导入订阅并选择 Mihomo，再按需开启服务模式和 TUN。沿用手动代理设置前，先核对监听端口。

## 部署新机器

在 `hosts/<hostname>/` 下添加 `default.nix` 和该机器的硬件配置，并在主机配置中声明用户名、桌面选择、引导器及其他设备专属设置。`flake-file.nix` 会自动发现主机目录。

DeepSeek Harness 的 Git 版 CLI 和桌面版使用 `mooling` Cachix 缓存。图形主机为 Axolotl Launcher 启用 `axlmc` 缓存。使用未打补丁的上游 Umbriel 的主机还会启用 `noctalia` 缓存，用于合成器和门户。各输入保留自己锁定的 Nixpkgs。新的守护进程配置在系统激活后才生效。新增缓存时，为避免首次构建回退到本地编译，请先按[维护说明](MAINTENANCE.zh.md#上游二进制缓存)核对缓存公钥，确认信任维护者后，将相应的 `extra-substituters` 和 `extra-trusted-public-keys` 传给首次构建命令。

## 日常使用

```fish
cd ~/nixos-config
nixos-rebuild-nom switch --flake ~/nixos-config#mooling-laptop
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

- DMS 的 Niri 入口配置由 Home Manager 声明，DMS 维护的配置片段和初始设置保持可写。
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
