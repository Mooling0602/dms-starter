# Noctalia Shell

本层提供 Noctalia v5，并支持选择合成器和登录管理器。

支持：

- 合成器：`umbriel`（默认）和 `niri`。
- 登录管理器：`noctalia-greeter`（默认）和 `dux-greeter`。

两个合成器都消费 `provide.my.displayBindings`。主机把逻辑显示器名称映射到物理输出、精确 mode、VRR 能力、缩放与旋转；合成器层据此生成各自的输出配置文件。

主机专属设置位于 `hosts/<host>/desktop/noctalia/`。共享桌面配置和主题处理位于 `shell.nix` 与 `theme-auto.nix`。Noctalia 读取的配置有明确优先级，界面写入的 `~/.local/state/noctalia/settings.toml` 可以覆盖声明的默认值。`zed.nix` 选择由社区 `zed` 模板渲染的 Noctalia Light 和 Noctalia Dark 主题，并合并到 `modules/home/defaults/ide.nix` 提供的 Zed 设置中。

行为说明见 [../../../CONTEXT.md](../../../CONTEXT.md)，上游规避方案见 [../../../MAINTENANCE.zh.md](../../../MAINTENANCE.zh.md)。

[English](README.md)
