# 主机专属桌面配置

在 [default.nix](default.nix) 中选择基础桌面和要构建的桌面模块：

```nix
my.desktop = "noctalia";
my.enabledDesktopLists = [ "noctalia" "dms" ];
```

`my.multipleDesktops` 默认为 `true`。列表必须包含基础桌面和至少一个其他受支持的桌面，不得重复。调整顺序不改变基础桌面。[variants.nix](variants.nix) 负责添加显卡选项。特化更换桌面时，同时替换继承的桌面实现和主机扩展。

回退单桌面时，在同一声明中添加 `my.multipleDesktops = false;`，原列表可保留或删除。选 Noctalia 时只构建 `noctalia-intel` 和 `noctalia-nvidia`，两项均可在登录器按 F3 选择 Umbriel 或 Niri。改为 `my.desktop = "dms";` 时只构建 `dms-intel` 和 `dms-nvidia`，两项均使用 Niri。登录会话不增加启动项。

默认配置为每个世代构建四个启动目标。启动时选择桌面和渲染显卡，登录时选择会话。两种模式均保留 NVIDIA PRIME 应用卸载功能。

| 启动项 | 桌面 | 渲染显卡 | 登录方式 |
| --- | --- | --- | --- |
| `noctalia-intel`（基础系统） | Noctalia | Intel | Noctalia Greeter，默认 Umbriel，按 F3 可选 Niri |
| `noctalia-nvidia` | Noctalia | NVIDIA | Noctalia Greeter，默认 Umbriel，按 F3 可选 Niri |
| `dms-intel` | DMS | Intel | Dux Greeter，仅 Niri |
| `dms-nvidia` | DMS | NVIDIA | Dux Greeter，仅 Niri |

回退到 systemd-boot 时，第 94 代平铺四个启动项。`noctalia-intel` 显示在世代号之后的系统标签中，标识基础系统，不额外创建第四个特化。其余三个名称显示在世代号之前。第 93 代的 Noctalia 仍使用无标签的普通项和 `nvidia-compositor`。

配置中的 GRUB 菜单先列出 Noctalia 和 DankMaterialShell，进入桌面后依次列出 NVIDIA 和 Intel。没有历史偏好时，倒计时结束会启动 Noctalia 和 NVIDIA，而非 Intel 基础系统。每个桌面单独记忆显卡。单桌面模式直接列出显卡，不覆盖已记忆的桌面。例如，先选 DMS 和 Intel，临时改用 Noctalia 单桌面，再开启多桌面时仍优先选择 DMS。

在仓库根目录运行 `nix eval --offline --impure --json --file tests/laptop-desktops-eval.nix` 检查启动项映射与桌面隔离。按存储布局和可用系统闭包选择已验证的回退项，不设世代编号下限。参见 [GRUB 试启动与恢复方案](../GRUB.zh.md)。

[English](README.md)
