# Noctalia Shell

本层提供 Noctalia v5，并支持选择合成器和登录管理器。

支持：

- 合成器：`umbriel`（默认）和 `niri`。
- 登录管理器：`noctalia-greeter`（默认）和 `dux-greeter`。

笔记本的主机配置等效于下例，同时提供两个会话。若只要 Niri，将默认值改为 `"niri"`，列表改为 `[ "niri" ]`。显式指定列表后，单独修改默认值不会移除另一个会话。

```nix
my.defaultCompositor = "umbriel";
my.compositors = [ "umbriel" "niri" ];
```

启动时选显卡，在 Noctalia Greeter 按 F3 选合成器。切换会话前先注销。两个会话共用一份 Noctalia 服务，配置分别位于 `~/.config/umbriel/config.toml` 和 `~/.config/niri/config.kdl`。Portal 后端跟随实际运行的合成器，而不是默认项。Dux 可以用 Niri 运行登录界面，不必同时提供 Niri 用户会话。

在仓库根目录执行 `nix build --offline --no-link --impure --file tests/noctalia-sessions.nix`，可用 Nixpkgs 版 Niri 检查笔记本两种显卡配置、调色板、Portal 文件和登录器会话枚举。该测试不覆盖笔记本开发版 Niri 和交互式登录。部署后应在不重启的情况下依次登录 Umbriel、Niri、Umbriel，每次检查 `echo "$XDG_CURRENT_DESKTOP"`、`systemctl --user is-active noctalia niri umbriel`，并测试屏幕共享与输入捕获。这三个单元中应只有 Noctalia 和所选合成器处于活动状态。

两个合成器都消费 `provide.my.displayBindings`。主机把逻辑显示器名称映射到物理输出、精确 mode、VRR 能力、缩放与旋转；合成器层据此生成各自的输出配置文件。

主机专属设置位于 `hosts/<host>/desktop/noctalia/`。共享桌面配置和主题处理位于 `shell.nix` 与 `theme-auto.nix`。Noctalia 读取的配置有明确优先级，界面写入的 `~/.local/state/noctalia/settings.toml` 可以覆盖声明的默认值。`zed.nix` 选择由社区 `zed` 模板渲染的 Noctalia Light 和 Noctalia Dark 主题，并合并到 `modules/home/defaults/ide.nix` 提供的 Zed 设置中。

行为说明见 [../../../CONTEXT.md](../../../CONTEXT.md)，上游规避方案见 [../../../MAINTENANCE.zh.md](../../../MAINTENANCE.zh.md)。

[English](README.md)
