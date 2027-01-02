# 主机专属桌面配置

在 [default.nix](default.nix) 中选择基础桌面和要构建的桌面模块：

```nix
my.desktop = "noctalia";
my.enabledDesktopLists = [ "noctalia" "dms" ];
```

`my.multipleDesktops` 默认为 `true`。列表必须包含基础桌面和至少一个其他受支持的桌面，不得重复。调整顺序不改变基础桌面。[variants.nix](variants.nix) 负责添加显卡选项。特化更换桌面时，同时替换继承的桌面实现和主机扩展。

回退单桌面时，在同一声明中添加 `my.multipleDesktops = false;`，原列表可保留或删除。选 Noctalia 时只构建 `noctalia-intel` 和 `noctalia-nvidia`，两项均可在登录器按 F3 选择 Umbriel 或 Niri。改为 `my.desktop = "dms";` 时只构建 `dms-intel` 和 `dms-nvidia`，两项均使用 Niri。登录会话不增加启动项。

默认配置下，systemd-boot 在同一世代平铺四个启动项。启动时选择桌面和渲染显卡，登录时选择会话。两种模式均保留 NVIDIA PRIME 应用卸载功能。

| 启动项 | 桌面 | 渲染显卡 | 登录方式 |
| --- | --- | --- | --- |
| `noctalia-intel`（默认） | Noctalia | Intel | Noctalia Greeter，默认 Umbriel，按 F3 可选 Niri |
| `noctalia-nvidia` | Noctalia | NVIDIA | Noctalia Greeter，默认 Umbriel，按 F3 可选 Niri |
| `dms-intel` | DMS | Intel | Dux Greeter，仅 Niri |
| `dms-nvidia` | DMS | NVIDIA | Dux Greeter，仅 Niri |

`noctalia-intel` 显示在世代号之后的系统标签中，标识基础系统，不额外创建第四个特化。其余三个名称显示在世代号之前。第 93 代的 Noctalia 仍使用无标签的普通项和 `nvidia-compositor`。

在仓库根目录运行 `nix eval --offline --impure --json --file tests/laptop-desktops-eval.nix` 检查启动项映射与桌面隔离。保留符合当前存储布局且已验证的回退项。本机不得启动第 86 代或更早的世代。

[English](README.md)
