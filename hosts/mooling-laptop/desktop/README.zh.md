# 主机专属桌面配置

本目录保存 `mooling-laptop` 的桌面覆盖配置。在 `hosts/mooling-laptop/default.nix` 中用静态 `desktop` 绑定选择当前桌面，再把设备相关的桌面设置放在对应子目录中。

对于 DMS Niri 和 Noctalia 的 Niri 或 Umbriel，普通启动项选择 Intel 渲染合成器，`nvidia-compositor` 特化启动项选择 NVIDIA。两种模式都保留 NVIDIA PRIME 卸载，游戏仍可按需使用独显。systemd-boot 分别列出两个启动项，不提供可折叠的子菜单。依赖新配置前请测试新世代，并保留旧世代用于回退。

[English](README.md)
