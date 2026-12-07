# AI Agents Rules

## 工作流程

每次修改配置时按此顺序操作：

1. **修改**：编辑配置文件

2. **提交交给用户执行**：不要擅自 `git commit`、`git push`，也不要执行 `git reset --hard`、`git rebase`、`git checkout -- <file>`、强制推送或改写历史等有风险的 git 操作。改完后把拟定的提交信息连同改动清单交给用户审查，由用户自己提交并推送。只读的 git 命令（`git status`、`git diff`、`git log`、`git show`）可以正常使用。

3. **重建切换由用户执行**：`sudo nixos-rebuild switch --flake ~/nixos-config#<hostname>`（`<hostname>` 即 `hosts/` 下的目录名，本机为 `mooling-laptop`）存在退出当前所有运行中的应用的风险，所以不要代为执行，由用户自己运行并确认输出无报错。构建与检查类命令（`nix build`、`nix flake check`）不切换当前系统，可以照常使用。

> 重建前保持工作树干净，可以避免 `warning: Git tree '/home/mooling/nixos-config' is dirty` 警告和 git 未暂存引发的重建报错。因此固定顺序是：代理修改并交出提交信息 → 用户提交 → 用户重建。

4. **提交信息格式**：使用语义化格式（`fix:`、`feat:`、`refactor:` 等），不添加任何 `Co-Authored-By` 之类的尾注。交给用户的草案同样按此格式书写。

5. **外观与设置优先声明式**：需要调整外观或行为时改 Nix 配置（如 `programs.noctalia.settings`）并交付提交，由用户重建后生效；不用图形设置、`noctalia msg config-set` 或手工编辑 `~/.local/state/` 下的运行时文件来改当前状态。这些文件只读取用于核对，写入一律视为修改本地配置。

尊重用户自行修改和管理的意愿：提交、推送与重建切换一律由用户执行；安装、删除、切换桌面等其它有实际影响的操作只在用户明确授权后进行；其余情况只交付改动与提交信息草案。

## 代码编辑规范

- **注释语言**：Nix 代码中的注释统一使用英文。文档（Markdown）跟随其当前所用语言，简体中文文档继续使用中文，英文文档继续使用英文。
- **连接符**：减少连接符的使用。需要引出说明或分隔并列内容时，优先使用冒号、逗号或重写为自然语句；确有必要时统一使用半角 `-`，不使用 `—`、`–` 或 `--`。
- 上述范围仅限注释与文档正文。程序生成或备份抓取的内容、命令行参数、代码片段、路径、文件名，以及上游补丁内容中的连字符保持原样。

## 维护清单

- `MAINTENANCE.md` 记录临时构建绕过、外部功能补丁、任何替代上游包源的 fork（不限定所有者）及配置例外的原因、上游链接、移除条件和复查命令。
- 两份文档分工：本文档只写代理需要遵守的规则、模块结构与关键设计决策；原因、证据、上游链接、移除条件与复查方法只写在 `MAINTENANCE.md`，本文档不复述，需要时引用即可。
- 更新 `flake.lock`、相关依赖或覆盖时，可以先检查该清单；上游已修复时删除（或者归档）对应覆盖，并按文档完成验证。

## 关键设计决策

1. **DMS/Niri 运行配置不进行声明式管理**：不声明 `programs.dank-material-shell.session`，也不通过 `xdg.configFile` 或 `mkOutOfStoreSymlink` 挂载 `~/.config/niri/config.kdl` 和 `~/.config/niri/dms/*.kdl`。DMS 拥有自身运行配置和 `~/.config/niri/`，避免图形设置只读或重启后被 Nix 覆盖。

2. **DMS 用 systemd 管理**：`systemd.enable = true`，不用 `niri.enableSpawn`。DMS 崩溃会自动重启。

3. **Qt 环境变量写 environment.d**：`systemd.user.sessionVariables` 同时设置了 `QT_QPA_PLATFORMTHEME=qt6ct` 和 `QT_QPA_PLATFORMTHEME_QT6=qt6ct`，确保 niri 和 DMS 启动的应用都能拿到正确的 Qt 变量。niri 里也设了一份同样的值（`programs.niri.settings.environment`）。两者保持一致。

4. **字体分两级**：系统级 `fonts.packages`（greeter 可见）+ 用户级 `home.packages`（fontconfig 使用）。

5. **壁纸/头像资源仍由 Nix 提供**：壁纸文件通过 `home.file` 拷贝到 `~/.local/share/wallpapers/`，头像通过 `home.file` 设置；DMS 的具体 session 设置由 DMS 自己写入。

6. **NvChad Lua 配置独立仓库**：`nix4nvchad` 继续负责包装 Neovim 和运行时依赖，`nvchad-starter` 跟随 `github:Mooling0602/NvCfg`。主仓库只保留 `programs.nvchad.enable` 和 `extraPackages`。主题在 NvCfg 的 `lua/chadrc.lua` 内声明（`catppuccin` / `catppuccin-latte`），明暗由 XDG portal 的 `org.freedesktop.appearance color-scheme` 选择，面板底色再由 Noctalia 层的自定义模板 `nvim-palette` 对齐（见 `MAINTENANCE.md`），都不依赖 DMS。`backup = false`：该模块每次激活都会把 store 配置整体复制到 `~/.config/nvim`，开启备份会按时间戳累积目录（曾达 110 个）；配置已完全声明式管理，无需备份。

7. **用户名和主机名参数化（身份下沉到主机目录）**：`flake.nix` 只枚举 `hosts/` 下的主机目录（目录名即主机名）并通过 `specialArgs` 注入 `hostname`，`nixosConfigurations` 由 `lib.genAttrs` 生成；设备身份写在各自 `hosts/<host>/default.nix` 顶部的 `my.username` / `my.hostname`，多设备共用仓库时不会互相冲突。`modules/system/users.nix`、`hosts/*/nix-builder.nix`、`modules/home/default.nix` 均通过 `${hostname}`（specialArgs）或 `${config.my.username}`（系统模块）引用，`flake.nix` 内不得出现具体用户名或主机名字符串。

8. **桌面模块分三层，切换靠 `let` 绑定**：`hosts/<host>/default.nix` 顶部的 `let desktop = "<name>";` 同时决定 `my.desktop` 的值与 `imports` 中 `./desktop/${desktop}/default.nix` 的路径；该目录再导入 `modules/desktop/<name>/` 下的实现（系统层 `system.nix` + Home Manager 层 `default.nix`）。**必须用 `let` 而非 `config.my.desktop`**：`imports` 求值早于 `config`，引用 `config` 会导致无限递归。一致性校验由**实现模块自己直接断言**：`modules/desktop/<name>/system.nix` 断言 `config.my.desktop == baseNameOf ./.`（即实现所在目录名），两侧来源独立（一处是 host 文件手写的 `let` 绑定，一处是文件实际所在目录），因此在任何主机上都通用，且重命名实现目录后自动跟随、无需手工同步。另由 `modules/system/config.nix` 用 `my.desktopImplementationLoaded` 兜底断言「至少加载了一个实现」，覆盖漏导入实现时连实现侧断言都不存在的情况。

9. **桌面专属的 Home Manager 配置由桌面层用 `home-manager.sharedModules` 挂载**：桌面无关的 HM 模块才放在全局接线模块 `modules/core.nix` 的 `home-manager.users.<name>.imports` 里（原位于 `flake.nix`，分拆后接线由 `modules/core.nix` 承接）。**禁止**把 DMS 生态的模块（`dms.homeModules.dank-material-shell`、`danksearch`、`dankcalendar`）或桌面专属的 `home.activation` 步骤写进 `modules/core.nix`，否则切换桌面后仍然生效（曾导致 KDE 下残留 `dms.service`、`dsearch.service`、`fcitx5-dms-theme-sync` 及 `restoreDesktopConfig` 激活步骤）。系统层模块经 `specialArgs` 拿到 `inputs`，可直接引用自己桌面所需的 input，无需在 `modules/core.nix` 为该桌面加 overlay 或 `extraSpecialArgs`。

10. **Noctalia 桌面层与 DMS 并列，外观声明式、niri 配置按会话隔离**：`modules/desktop/noctalia-with-niri/` 的 shell 取锁定 nixpkgs 的 `noctalia` 5.6.0，登录器用 `services.displayManager.dux-greeter`，两者都不新增 flake input。外观（头像、壁纸、配色、应用配色模板）由 `programs.noctalia.settings` 声明进 `~/.config/noctalia/config.toml`：Noctalia 先读该目录的 `*.toml`、最后读界面写入的 `~/.local/state/noctalia/settings.toml`，因此声明默认值不会挡住在图形界面里修改，与决策 1 的「DMS 拥有运行配置」并不冲突。niri 侧不共用 DMS 的 `~/.config/niri/config.kdl`，改读 `~/.config/niri-noctalia/config.kdl`。`gtk.enable` 不启用；共享桌面模块启用 `qt.enable` 并通过 `qt.qt6ctSettings` 声明 qt6ct，模板渲染出的应用配色文件保持可写。深浅色按日出日落自动切换，壁纸另由钩子跟随模式。具体原因与复查方法见 `MAINTENANCE.md`。

## Niri 配置文件管理

- `~/.config/niri/config.kdl` 和 `~/.config/niri/dms/*.kdl` 是普通可写文件，由 DMS/Niri 在运行时管理（决策 1）。
- DMS/Niri 可变配置快照保存在 `user_profiles/mooling/desktop-config/`，仅用于备份和审查；Noctalia 层唯一可写的 KDL 是 `~/.config/niri-noctalia/custom.kdl`，单独往返于 `user_profiles/mooling/niri-noctalia/`。
- 需要重新生成时：`echo -e "1\n1-3\n1\ny" | DMS_PRIVESC=sudo dms setup`
- 需要版本化时，从 `~/.config/niri/` 和 `~/.config/DankMaterialShell/` 更新快照，再用 `git diff` 审查，确认后把改动与提交信息交给用户提交。

## noctalia-with-niri 桌面层

`modules/desktop/noctalia-with-niri/` 是与 `dms-with-niri` 并列的桌面层，目前由 `hosts/vmware` 使用；`hosts/mooling-laptop` 已切到 `umbriel-with-noctalia`，切回只需把主机文件顶部的 `desktop` 改回来。其它主机切换同理，并在 `hosts/<host>/desktop/noctalia-with-niri/` 准备同名目录。

### 组成与来源

- shell：锁定 nixpkgs 里的 `noctalia` 5.6.0（C++ 写的 v5，不是 Quickshell 的 v4 `noctalia-shell`），cache.nixos.org 已缓存，不需要本地编译。没有采用上游 flake 的 cachix 缓存：官方说明 `inputs.nixpkgs.follows` 会改变推导哈希、导致缓存失效，而缓存命中正是选 nixpkgs 版本的理由。
- 登录器：`services.displayManager.dux-greeter`（nixpkgs 自带模块，界面跑在 niri 里，并用 `configHome` 复用 `~/.config/DankMaterialShell` 的既有外观）。不能用 `noctalia-greeter`：它自带的 wlroots 合成器在这台 VM 的 vmwgfx 上无法处理 dmabuf 缓冲，两次绕过均失败，证据见 `MAINTENANCE.md`。

### 配置分层与外观

Noctalia 按目录读配置：`~/.config/noctalia/*.toml` 先读，界面写入的 `~/.local/state/noctalia/settings.toml` 最后读并覆盖。所以 `programs.noctalia.settings`（Home Manager 生成只读的 `config.toml`）既能声明默认外观，也不会挡住图形设置菜单。声明集中在 `modules/desktop/noctalia-with-niri/default.nix`，深浅色切换所需的坐标与钩子在同目录的 `theme-auto.nix`：

- 头像：`shell.avatar_path = "~/.face"`，即 `modules/home/mooling/avatar.nix` 安装的文件。Noctalia 会同时更新 AccountsService 的 `IconFile`，其它读 AccountsService 的组件（如登录界面）可复用同一张头像。
- 壁纸：`enabled` + `directory = "~/.local/share/wallpapers"`（`modules/home/defaults/theme.nix` 放置的深浅两张）。`wallpaper.default.path` 指向深色那张，但它只是首次启动的种子，实际显示哪张由 `theme-auto.nix` 的钩子按当前模式挑选。
- 配色：`source = "wallpaper"` 加 `wallpaper_scheme = "m3-content"`，沿用 DMS 时期由壁纸生成调色板的方式；想固定调色板就改成 `source = "builtin"` 与调色板名。
- 深浅色：`theme.mode = "auto"`，`shell_mode` 默认 `follow`，所以状态栏、各应用配色模板与壁纸一起翻转。
- 应用配色模板：`alacritty`、`ghostty`、`gtk3`、`gtk4`、`qt`、`kcolorscheme`，加上本层自定义的 `kitty-colors`、`niri-colors`、`nvim-palette`。上游内置的 `niri`、`kitty` 模板与社区 `neovim` 模板都因副作用不启用，各自的替代方案、代价与移除条件见 `MAINTENANCE.md`。`kcolorscheme` 的输出 `~/.local/share/color-schemes/noctalia.colors` 同时是 fcitx5 候选窗同步脚本的数据源。
- 设置界面里挑过的外观与控件偏好已按项固化进 `config.toml`（状态栏、Dock 与图标阴影、热区动作、锁屏模糊与空密码及组件布局、日历与事件地点、蓝牙、插件与插件挂件、启动器固定应用、Shell 字体/秒级时间/半透明设置窗/屏幕圆角/应用操作/systemd 启动、Umbriel 概览关闭、时钟/电池/媒体/网络四个控件、`btop` 内置模板与 `fcitx5`/`fzf`/`starship` 社区模板）。除凭据与壁纸外尽量声明式；筛法、刻意排除的运行时状态与生效边界见 `MAINTENANCE.md`。
- 仍由运行时可写、不由 Home Manager 占用的文件：模板渲染出的 `~/.config/gtk-{3,4}.0/noctalia.css`、`~/.config/qt{5,6}ct/colors/noctalia.conf`、`~/.local/share/color-schemes/noctalia.colors`、终端的 `noctalia*` 主题文件，以及 DMS 拥有的 `~/.config/niri/`。`gtk.enable` 不启用；共享 `ui.nix` 通过 `qt.qt6ctSettings` 声明只读的 `~/.config/qt6ct/qt6ct.conf` 并选择动态生成的 KDE 配色，qt6ct 的设置须修改 Nix 配置而不是图形界面。同目录下给 GTK 应用做毛玻璃的 `noctalia-glass.css` 与承载它的 `gtk.css` 也属于这一类，细节见 `MAINTENANCE.md`。

### 深浅色自动切换

`theme.mode = "auto"`，位置与钩子都在 `theme-auto.nix`：`address = "赣州"` 加坐标 `25.70387` / `115.34822`。Noctalia 解析 `auto` 的顺序是 `auto_locate`（按 IP 定位）、非空 `address`（地理编码）、手填坐标；`auto_locate` 关闭是因为 VM 的出口 IP 会定位到机房，离线且没有缓存时回落到坐标。`custom_schedule` 保持关闭，开启它必须同时给出 `sunset` 与 `sunrise`，否则 `noctalia config validate` 会判为配置错误。Noctalia 只翻转自己的调色板、不会重新应用壁纸图，所以 `hooks.started` 与 `hooks.theme_mode_changed` 指向同一个脚本，按解析后的模式切换壁纸，副作用是图形界面手动选的壁纸会在下一次模式翻转时被覆盖。坐标取舍、钩子细节与复查方法见 `MAINTENANCE.md`。注意 `~/.local/state/noctalia/settings.toml` 里若残留 `[theme] mode = "dark"`，会盖过 `config.toml` 的 `auto`（旧版本装过的手动覆盖），用 `noctalia msg theme-mode-set auto` 或在界面里改一次即可。

### 会话与切换

- shell 由 `programs.noctalia.systemd.enable` 的用户服务拉起，target 是 `graphical-session.target`（niri 会话会启动它），所以不需要 niri 的 `spawn-at-startup`：niri 配置之所以声明式，是为了配置隔离，不是为了启动 shell。
- 锁屏走 PAM 的 `login` 服务，没有独立的 PAM service 可挂钩。`modules/optional/howdy.nix` 出于解锁 GNOME Keyring 的考虑在 `login` 上禁用了 Howdy，因此 Noctalia 的锁屏一律要求密码；恢复人脸认证会连带影响 greeter。
- 登录器用 `dux-greeter`，并保留 `getty@tty2` 作逃生通道：模板实例单元必须同时声明 `wantedBy = [ "getty.target" ]`，只设 `enable` 不会启动。原因与核对方法见 `MAINTENANCE.md`。
- 登录后核对：`journalctl --user -u niri | grep "loaded config"` 应为 `~/.config/niri-noctalia/config.kdl`，`systemctl --user show niri.service -p Environment` 应含 `NIRI_CONFIG`，`systemctl --user status noctalia.service` 应为 active。

### niri 配置隔离

两个桌面模块此前共用 `~/.config/niri/config.kdl`，切桌面会互相留下 include 与键位。现在按会话隔离：

- niri 支持 `-c/--config` 与 `NIRI_CONFIG` 环境变量。本层在 `system.nix` 里给 `systemd.user.services.niri` 加 drop-in（`environment.NIRI_CONFIG`），指向 `~/.config/niri-noctalia/config.kdl`；`dms-with-niri` 完全不设该变量，继续读默认路径。一次会话只读一个配置，两个桌面互不读写。
- 本层配置是声明式的：`modules/desktop/noctalia-with-niri/niri-config.kdl`（真实 KDL，便于 review 与 `niri validate`）。`niri.nix` 在构建期把该配置、渲染后的配色与 `niri-custom-default.kdl` 一起放进临时目录跑 `niri validate`：相对 include 按 niri 收到的那条路径所在目录解析（已用软链实测：软链目录生效，而不是 store 里的真实文件所在目录）。占位符 `@REGION_RECORD@` 与 `@NIRI_INPUT_PORTAL@` 在构建时替换为实际路径，文件本身不含用户名或主机名。
- 主机专属设置走 `include "host.kdl"`，放在共享默认值之后因此覆盖默认值：`hosts/vmware/desktop/noctalia-with-niri/niri-host.kdl` 给出 `Virtual-1` 的 mode/scale，同目录的 `niri-host.nix` 通过 `home-manager.sharedModules` 用 `lib.mkForce` 覆盖层里那份空默认文件（host 桌面目录是作为系统模块导入的，不能直接设 HM 选项）。
- 配色走 `include "noctalia.kdl" optional=true`，指向由自定义模板 `niri-colors` 渲染的同名文件，不再碰 DMS 的 `~/.config/niri/`。构建期额外断言「两个文件都已就位时不得出现 `optional include not found`」，避免 include 名与模板 `output_path` 改歪后无声退回默认配色（可选 include 缺失只警告、退出码仍为 0）。
- 手工叠加修改走 `include "custom.kdl" optional=true`，放在两个 include 之后：`~/.config/niri-noctalia/custom.kdl` 是唯一可写的 KDL，由 `niri.nix` 的 `home.activation.seedNiriCustomConfig` 在文件缺失时播种一份带注释的模板，之后不再改写，删掉即可恢复模板。它不能放进 `xdg.configFile`（那会变成只读 store 符号链接）。图形化编辑用 NiriMod，`nirimod` 命令已注入 `--config` 指向这个文件。各节合并粒度、背景模糊与概览壁纸的声明方式、NiriMod 的传参注意事项都在 `MAINTENANCE.md`。
- 失败行为：`custom.kdl` 缺失只警告、不致命；文件存在却语法错误则 `niri validate` 退出码为 1（`optional=true` 也挡不住），热重载会保留当前配置并弹出提示，但下次登录会退回 niri 内置默认配置。因此改动后应先 `niri validate -c ~/.config/niri-noctalia/config.kdl` 再重启会话。
- `custom.kdl` 的备份往返：`./scripts/backup.sh niri-custom-snapshot mooling` 抓取到 `user_profiles/mooling/niri-noctalia/custom.kdl`，`niri-custom-apply` 覆盖回机器（恢复前连同真实的 `config.kdl`、`host.kdl`、`noctalia.kdl` 一起校验，不过直接拒绝）。
- 手动命令与嵌套运行的 niri 不经过该单元，默认仍读 `~/.config/niri/config.kdl`，需要时自行加 `-c`。

### 从 DMS 层移植时的取舍

| DMS 层的部分 | 在 noctalia 层的处置 |
|---|---|
| `packages.nix` 的 `xwayland-satellite` | 保留。niri 自身会 spawn 它（二进制内含该集成），与 shell 无关。 |
| `xdg-portals.nix` 的门户路由、Settings 提供方剔除、`niri-input-portal` 单元 | 保留。全部属于 niri/KDE/GNOME 层，随桌面层加载。 |
| `terminal.nix` 引用 matugen 生成的配色 | 改写：alacritty 用 `themes/noctalia.toml`、kitty 用 `include themes/noctalia.conf`、ghostty 用 `theme = noctalia`。 |
| `ui.nix` 的 Qt 会话变量 | 保留，取值与 DMS 层一致；启用 `qt.enable`，以 `qt.qt6ctSettings` 声明 qt6ct 配置。 |
| `ui.nix` 的可写 `adw-gtk3` 副本 | 只保留 `adw-gtk3` 包本身。Noctalia 仅导入 `noctalia.css` 并切换 gtk-theme，不像 DMS 那样原地改样式表；GTK 应用自己的透明背景改由激活步骤投放 `noctalia-glass.css`（见 `MAINTENANCE.md`）。 |
| `fcitx-theme-sync.nix` | 移植：数据源改用 `noctalia.colors`，生成的 fcitx 主题目录沿用 `classicui.conf` 里固定的 `dms-plasma` 名字，详见 `MAINTENANCE.md`。 |
| `keyboard-backlight-sync.nix` | 移植：同样改读 `noctalia.colors`，单元换名为 `noctalia-keyboard-backlight-sync`；仍是**系统级**单元，因为 sysfs 属性归 root，详见 `MAINTENANCE.md`。 |
| `backup.nix` 的 DMS/Niri 快照自动恢复 | 未移植，见下方缺口。 |
| `security.pam.services.dankshell` 与 Howdy 联动 | 不需要。Noctalia 走 PAM 的 `login` 服务，理由见上。 |
| `services.displayManager.dux-greeter` 与用户的 `dms-greeter` 组 | 保留：它是这台 VM 上唯一能用的登录器，原因见缺口与 `MAINTENANCE.md`。 |
| `system.nix` 的 gpu-screen-recorder polkit 规则 | 在本层复制一份（内容与 DMS 层一致）。每个主机只加载一个桌面实现，两份规则不会同时生效；放在本层可以让规则随桌面一起消失。 |

### 尚未处理的缺口

- **`backup.nix` 的快照自动恢复**：`user_profiles/mooling/desktop-config/` 仍是 DMS 形态（`settings.json` 等），Noctalia 侧没有对应快照，也没有与 `restoreDesktopConfig` 对应的自动恢复激活步骤（本层唯一可写的 KDL 是 `custom.kdl`，它由 `seedNiriCustomConfig` 播种、不参与自动恢复）。niri 侧的手工往返可用 `scripts/backup.sh niri-custom-snapshot` 与 `niri-custom-apply`；若将来要把 Noctalia 外观也纳入快照，需要新开一个与 `desktop-config` 并列的组件目录，不要去改 DMS 形态的那份。

### 认证代理

- **polkit 认证代理由 Noctalia 自带，上游默认关闭**：`shell.polkit_agent` 默认 `false`，本层在 `default.nix` 里显式开启。本层没有导入 niri-flake 的 Home Manager 模块，所以不存在 `niri-flake-polkit` 单元，也没有第二个候选代理，会话里的图形授权全部由它回答。核对命令：`noctalia config export | grep polkit` 应包含 `polkit_agent = true`，且 `journalctl --user -u noctalia | grep polkit` 应出现 `registered Polkit authentication agent at /org/noctalia/PolkitAuthenticationAgent` 与 `polkit authentication agent active`。注意代理不占用系统总线上的知名名字：`busctl --system ... GetNameOwner s org.freedesktop.PolicyKit1.AuthenticationAgent` 会答 `The name does not have an owner`，它是经 Authority 的注册接口挂上去的，判断代理是否存在要看日志而不是这个名字。图形设置里仍可在 Security 分组关闭它，界面写的是 `~/.local/state/noctalia/settings.toml`，优先级高于本层的 `config.toml`。

## umbriel-with-noctalia 桌面层（试验）

`modules/desktop/umbriel-with-noctalia/` 与 `noctalia-with-niri` 并列：同一套 Noctalia 外观，合成器换成 Noctalia 团队的 Umbriel。**`hosts/mooling-laptop` 已启用**；切回 niri 只需把 `hosts/mooling-laptop/default.nix` 顶部的 `desktop` 改回 `noctalia-with-niri`。

- **配置是真实 TOML**：`umbriel.nix` 通过 `xdg.configFile` 把 `umbriel-config.toml` 安装成只读的 `~/.config/umbriel/config.toml`（本层不导入上游 Home Manager 模块）。主机输出放在 `hosts/<host>/desktop/umbriel-with-noctalia/umbriel-host.toml`，通过同目录 `umbriel-host.nix` 覆盖 layer 的 `host.toml`（`lib.mkForce`），由配置末尾的 `[include.optional]` 引入。Noctalia 的调色板由 `user.umbriel-colors` 模板渲染到 `noctalia.toml`，不启用官方 `umbriel` 内置模板，原因见 `MAINTENANCE.md`。
- **构建期校验**：`system.nix` 用本层安装的同一份 Umbriel 二进制对 `umbriel-config.toml` 跑 `umbriel config validate`，校验后的文件经 `home-manager.extraSpecialArgs` 交给 `umbriel.nix` 安装。主机 TOML 不在构建期校验，改动后应在会话里跑一次 `umbriel config validate`。
- **共享模块**：`terminal.nix`、`ui.nix`、`fcitx-theme-sync.nix`、`theme-auto.nix` 从 `noctalia-with-niri` 导入，不复制；主机侧键盘背光单元也从 sibling 主机目录导入。改这些文件要同时验证两个桌面层。
- **门户**：NixOS 模块安装 `xdg-desktop-portal-umbriel`；`xdg-portals.nix` 把 ScreenCast、Screenshot、InputCapture 与 GlobalShortcuts 指过去，因此本层不需要 `niri-input-portal`，也没有 `Mod+Shift+Space` 逃生键。
- **登录器**：本层用 `services.displayManager.noctalia-greeter`（greetd 加其自带的 wlroots 合成器），不再启用 `programs.niri`，登录界面与会话合成器互相独立。外观由 `shell.greeter_sync.auto_sync` 推送到 `/var/lib/noctalia-greeter/`，`passwordlessSyncUsers` 只放开外观与输出同步。`getty@tty2` 保留为逃生通道。VMware 主机仍留在 `noctalia-with-niri` 与 dux-greeter，原因见 `MAINTENANCE.md`。
- **包与模块来自 nixpkgs**：锁定 nixpkgs 已收录 `umbriel`、`xdg-desktop-portal-umbriel` 与 `programs.wayland.umbriel`，不新增 flake input，也就能命中 `cache.nixos.org`。版本跟随 nixpkgs，若需要更新于 nixpkgs 的特性再评估上游 `cachix` 分支，原因与复查方法见 `MAINTENANCE.md`。

## 已修复的关键问题

| 问题 | 方案 |
|------|------|
| config.kdl 反复冲突 | DMS/Niri 文件不再由 Home Manager 管理 |
| DMS 图形设置只读或重启丢失 | 移除 `programs.dank-material-shell.session` |
| Qt 应用 DMS 启动时 env 错误 | systemd.user.sessionVariables 写入 environment.d |
| Qt 标题栏风格 | `QT_WAYLAND_DECORATION=ssd` 与 `QT_WAYLAND_DISABLE_WINDOWDECORATION=1`，让 niri 提供 SSD |
| Dolphin 右键"打开方式"无应用 | `applications.menu` symlink |
| Noctalia 设置面板底部超出屏幕 | 该窗口是普通 toplevel 而非图层，固定请求 1080x920，超过本机 1365x768 的逻辑输出高度；窗口规则改为 `open-floating false` 加 `open-maximized true`，由布局收进工作区。不用 `open-maximized-to-edges`：它会设 xdg 的 Maximized 状态，圆角随之被清零 |
| 首次切到 noctalia 层时 Home Manager activation 失败 | ghostty 的 onFilesChange 校验钩子对尚未渲染的 `themes/noctalia` 返回非零，`set -e` 中止整个 activation，其后的 sd-switch 与 `custom.kdl` 播种都被跳过；改为由 `terminal.nix` 播种一个占位主题文件，并用 `entryBefore onFilesChange` 保证早于校验 |
| KDE Connect 指示器启动后没有托盘图标 | 它的 StatusNotifierItem 恒为 `Passive`（从不切换 Active），Noctalia 的 tray 默认 `hide_passive = true` 将其隐藏；层内声明 `widget.tray.hide_passive = false` |
| kdeconnectd 每次登录崩溃（could not connect to display） | 单元原来 `WantedBy = default.target`，早于图形会话环境启动，Qt 回退 xcb 插件失败，重启 5 次后 start-limit-hit；改为 `After`/`PartOf`/`WantedBy` 全部绑到 `graphical-session.target`，与 noctalia.service 同样拿到 `WAYLAND_DISPLAY` |
| 蓝牙不可用 | `hardware.bluetooth.enable` |
| 文件选择器走 GNOME | xdg-desktop-portal-kde + portals.conf |
| 终端配色不跟随系统 | 主题引用单列于 `modules/desktop/<desktop-module>/terminal.nix`；终端程序、字体与通用偏好留在 `modules/home/defaults/terminal.nix`，由 Home Manager 合并两侧配置 |
| DMS 不随系统启动 | 从 niri spawn 切换到 systemd 管理 |
| NVIDIA 驱动 | hardware.nvidia 配置 + Prime offload |
| fcitx5 Wayland 警告 | `waylandFrontend = true` |

## 未解决的问题

- niri 概览中工作区卡片的透明阴影边框：来源未定位（不是 shadow、不是 recent-windows、不是 m3Elevation）

## 社区信息

- 参见 https://github.com/AvengeMedia/DankMaterialShell/issues/1788
