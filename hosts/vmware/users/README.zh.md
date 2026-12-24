# 主机专属用户配置

本目录中的 `${username}.nix` 模块由 [modules/home/default.nix](../../../modules/home/default.nix) 以 `hosts/${hostname}/users/${username}.nix` 的路径导入。

`username` 是 Home Manager 根据 `my.username` 注入的参数，`hostname` 是 `flake.nix` 注入的主机目录名。只有两个值都与当前主机及文件名匹配时，该模块才会生效；否则可选导入会跳过并给出警告。

[English](README.md)
