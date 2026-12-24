# Host-specific user profiles

A `${username}.nix` module in this directory is imported by [modules/home/default.nix](../../../modules/home/default.nix) as `hosts/${hostname}/users/${username}.nix`.

`username` is the Home Manager argument derived from `my.username`, and `hostname` is the host directory name injected by `flake.nix`. The module applies only when both values match this host and this file's name; otherwise the optional import is skipped with a warning.

[简体中文](README.zh.md)
