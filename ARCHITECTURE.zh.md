# 架构

本文档定义系统的目标架构：配置按固定模块路径分层，机器相关的抽象配置收敛到 `config.my.*` 选项，跨层引用只允许沿本文档规定的方向发生。

`config.my.*` 下文简称 `my.*`，`config.provide.my.*` 下文简称 `provide.my.*`；前者承载抽象配置，后者承载层提供的内部选项。选项名区分大小写，统一使用 camelCase（如 `noDisplay`、`desktopLayer`、`userlist`）。

## 实现进度

截至 2026-12-25，以下状态针对 `refactor!` 分支及其待提交的后续改动。本文其余部分描述目标，不代表所有目标已经完成或经过运行验证。

### 已完成的代码调整

- 定义层已集中声明新的 `my.*` 选项，包含用户列表、本地化、无显示模式和通用桌面选择；已实现主机名、用户、位置和桌面加载相关断言。
- 定义层已将 `my.hostname` 校验为单个小写 DNS 标签，并将 `my.username` 与 `my.userlist` 的每个条目校验为可移植的小写登录名；共享 Home 包清单不再重复声明系统层已有的基础工具。
- 系统用户与 Home Manager 接线已支持多个用户，空用户列表回退到 owner；时区按显式值、中文环境推导和系统默认值处理。
- 用户权限已改为显式列表。`my.admins` 与 `my.inputAccessUsers` 默认只包含 owner，校验所有条目属于归一化后的受管用户列表，并分别授予具名用户管理员权限或图形主机输入设备访问；非 owner 账号默认两者都没有。
- Noctalia 已使用通用桌面、合成器和登录管理器选项；DMS 与 KDE 已调整桌面接线并拆分子层。各子层分别声明显示协议，各桌面层发布候选集合，定义层统一校验所选项。
- Noctalia 的 Niri 与 Umbriel 合成器已消费 `provide.my.displayBindings`。主机把显示策略与物理输出信息合并到这份内部映射中，桌面层据此生成合成器输出配置。
- 无显示模式已接入主机与共享模块，避免启用相关图形配置；原 DMS 桌面配置自动恢复模块已移除，独立备份脚本与现有快照保留。
- 已新增 `apps/` 并迁移共享应用、定制打包和多个应用专属覆盖；用户专属包清单与完整归属边界尚未全部整理完毕。
- `xembed-sni-proxy` 已由 DMS 与 Noctalia 桌面层挂载；Noctalia 的模板载荷与 WPS 外部脚本已迁入 `assets/` 和 `scripts/optional/`。
- `platforms/default.nix` 将 `x86_64-linux` 映射到仓库根目录，将 `aarch64-linux` 映射到 `platforms/aarch64-linux/`。两个 flake 各有生成的 `flake.nix`、独立的 `flake.lock` 和各自的 `nixosConfigurations`。共享声明不要求锁定相同版本，两个 flake 也不互相依赖。

### 验证情况与剩余工作

- 离线求值覆盖标识符、多用户、权限、无显示模式、时区、显示协议、笔记本 GPU wrapper、Noctalia 组合和输入声明。两个入口需分别运行 `check-flake-file`。求值通过本身不等于运行通过。
- `mooling-laptop` 的系统 toplevel 已在未激活且不生成持久 result 链接的情况下完成构建。重构配置尚未切换为运行系统，也未作为桌面会话运行；DMS 与 KDE 的实际运行行为仍待验证。
- `AGENTS.md` 只保留编码规则，项目事实已迁入 `CONTEXT.md`；文档统一为英文正文加 `.zh.md` 中文翻译，`AGENTS.md` 与 `CONTEXT.md` 不提供翻译。应用归属仍见下方待定问题；多用户权限策略已由 `my.admins` 与 `my.inputAccessUsers` 定义。
- 重构分支已变基到包含 zram、earlyoom 与 smartd 通知冲突修复的主线；这些配置已在主线运行。重构工作树已通过离线主机求值、求值测试与无激活构建，运行时行为仍待验证。

## 设计目标

- 系统安装的唯一识别单元是 `my.hostname`：一台机器对应 `hosts/<my.hostname>/` 下的一套完整配置，多机复用同一套模块，差异集中在主机目录。
- 配置按层组织：每层有固定的模块路径、明确的职责，以及只允许沿本文档声明方向发生的交叉引用。
- 只有 `my.*` 承载抽象配置。硬件、外设、内核、网络接口等机器相关声明留在机器层，不进入 `my.*`。
- 层与层之间只通过选项、`imports` 和 Home Manager 挂载点交互，不依赖目录之外的约定。

## 分层总览

| 层 | 模块路径 |
|---|---|
| 抽象配置模块 config & 定义层 | `definition/` |
| 机器层 Host Layer | `hosts/<config.my.hostname>/` |
| 系统层 System Layer | `modules/system/` |
| 引导加载器层 Bootloader Layer，属于系统层 | `modules/system/bootloader/<config.my.bootloader>/` |
| Home Layer | `modules/home/` |
| User Layer | `modules/home/<config.my.username>/` |
| 桌面环境层（简称桌面层） Desktop Layer | `modules/desktop/` |
| 登录管理器层 LoginManager Layer | `modules/desktop/<config.my.desktopLayer>/login-manager` |
| 显示合成器层 Compositor Layer | `modules/desktop/<config.my.desktopLayer>/compositor` |
| 可选功能层（简称可选层） Optional Layer | `modules/optional/` |
| 补丁层 Patch Layer | `patches/` |
| 应用程序层 Applications Layer | `apps/` |

不是层的目录：`overlays/` 存放 nixpkgs overlay，`utils/` 存放构建期工具，`scripts/` 存放运维脚本，`tests/` 存放跨层校验，`assets/` 存放资源，`user_profiles/` 存放运行时配置快照。`modules/core.nix` 是全局接线点，不是层。定义层校验位于 `definition/tests/`。

## config.my 选项

定义层是唯一允许定义 `my.*` 选项的地方；其它层可按职责设置或读取选项值。下表列出选项、定义与类型约束。

| 选项 | 定义 | 类型与默认 |
|---|---|---|
| `config.my.hostname` | 系统安装的唯一识别单元，以主机名为准 | string，无默认，必填 |
| `config.my.bootloader` | 导入引导加载器层的主机选择的安装器 | 枚举 `systemd-boot`、`grub`，无默认值 |
| `config.my.username` | 默认的 owner 主用户 | string，无默认，必填 |
| `config.my.userlist` | 在单一 `users` 用户组下支持的多用户列表 | list of string，默认 `[ ]` |
| `config.my.admins` | 授予 `wheel` 权限的管理员列表 | list of string，默认 `[ my.username ]` |
| `config.my.inputAccessUsers` | 图形主机上授予 `input` 与 `uinput` 权限的用户列表 | list of string，默认 `[ my.username ]` |
| `config.my.passwordlessSudo` | owner 是否可免密执行 sudo | bool，默认 `false` |
| `config.my.locale` | 语言区域 | string，默认 `en_US.UTF-8` |
| `config.my.timeZone` | 时区 | string，可缺省 |
| `config.my.solarLocation` | 昼夜交替识别用的地理位置 | 嵌套坐标，`latitude` 与 `longitude` 为 float 或 null，但两个元素的类型必须相同，默认都是 null |
| `config.my.noDisplay` | 定义机器是否需要图形化（照顾服务器场景） | bool，默认 `false` |
| `config.my.displayScale` | 绑定未显式指定 `scale` 时使用的默认缩放 | float，默认 `1.0` |
| `config.my.displayProtocol` | 定义图形化显示协议策略 | enum：`auto`、`wayland`、`x11`，默认 `auto` |
| `config.my.desktop` | 主机基础桌面，关闭多桌面时的唯一桌面 | string，桌面选择器必填 |
| `config.my.multipleDesktops` | 是否按启用列表构建多个桌面 | bool，默认 `true` |
| `config.my.enabledDesktopLists` | 包含基础桌面的已注册桌面模块名 | 字符串列表，默认 `[]`，单桌面模式忽略 |
| `config.my.desktopLayer` | 本启动目标实际使用的桌面层 | string，有图形时必填 |
| `config.my.defaultCompositor` | 登录时默认的合成器，保留 `my.compositor` 作为别名 | string，可为 null，缺省时用桌面层默认值 |
| `config.my.compositors` | 当前桌面配置的合成器会话 | 不重复的字符串列表，缺省时只含默认合成器 |
| `config.my.loginManager` | 定义图形化登录管理器（登录管理器抽象层是桌面层的子层） | string，缺省时用桌面层默认值 |
| `config.my.fileManager.useCustom` | 交由其他模块选择默认文件管理器 | bool，默认 `false` |
| `config.my.wine.enableFishOverrides` | 安装 Wine 环境变量的系统级 Fish 覆盖 | bool，默认 `false` |

### 层内部选项

层提供的内部选项放在 `provide.my.*`，不放在 `my.*`。以下选项由定义层集中定义，由主机或相应实现层提供值：

| 选项 | 定义 | 类型与默认 |
|---|---|---|
| `provide.my.compositorCandidates` | 所选桌面层提供的合成器集合 | string 列表，默认 `[ ]` |
| `provide.my.bootProfiles` | 按优先级排列的桌面标识、标题与显卡选择，映射至直接特化或基础系统 | 子模块列表，默认 `[ ]` 使用原生菜单 |
| `provide.my.loginManagerCandidates` | 所选桌面层提供的登录管理器集合 | string 列表，默认 `[ ]` |
| `provide.my.compositorDisplayProtocol` | 启用的合成器共同声明的协议 | string 或 null，默认 null |
| `provide.my.loginManagerDisplayProtocol` | 所选登录管理器声明的协议 | string 或 null，默认 null |
| `provide.my.desktopImplementationLoaded` | 桌面实现已导入的标志 | bool，默认 false |
| `provide.my.x11Monitor` | 有效缩放用于设置会话级 X11 `Xft.dpi` 的逻辑显示器 | 非空 string 或 null，默认 null |
| `provide.my.displayBindings` | 主机从逻辑显示器名称到输出选择器、精确 mode、VRR 能力、缩放与旋转的映射 | submodule attrset，默认 `{ }`；`scale` 默认 null，`transform` 默认 `0` |

### 用户

- 用户组固定为 `users`，作为非程序用户的默认组，不提供配置项，且不随主机改变。第三方程序自己创建或要求的用户、组不受此约束。
- `my.userlist` 支持多用户，`my.username` 是默认的 owner 主用户。
- 约定：`my.userlist` 只列主机上由本配置创建的自定义用户，系统内置用户与第三方程序创建的用户不在此列；列表为空时归一化为 `[ my.username ]`，非空时必须包含 `my.username`。
- 如果 `my.userlist` 的某个元素与第三方程序创建或要求的用户名重复，行为未定义。代码不做重名检查，复用者应在部署前自行核对。
- `my.admins` 列出通过 `wheel` 拥有管理员权限的用户，默认 `[ my.username ]`。所有条目必须属于归一化后的 `my.userlist`，且列表必须包含 `my.username`。额外管理员走正常的 `wheel` sudo 路径；`my.passwordlessSudo` 仍然仅作用于 owner。每个受管用户各自独立挂载 Home Manager 配置。
- `my.inputAccessUsers` 列出在图形主机上获得 `input` 与 `uinput` 权限的用户，默认 `[ my.username ]`，并遵循相同的受管用户归属与包含 owner 规则。默认仅 owner 获得 `video` 与 `render`；其他用户需要时可通过显式 NixOS `users.users.<name>.extraGroups` 声明补充。无显示主机不授予 `input`、`video`、`render` 或 `uinput` 组。所有受管用户默认保留 `networkmanager` 组。

### 本地化与时区

- `my.locale` 采用 `language_REGION.encoding` 形式，默认 `en_US.UTF-8`；中文环境改为 `zh_CN.UTF-8`。
- `my.timeZone` 的解析顺序：显式配置优先；未配置且 `my.locale = "zh_CN.UTF-8"` 时推导为 `Asia/Shanghai`；其余情况不做推导，保留系统默认值（NixOS 默认 UTC），需要时由系统层另行启用自动时区机制。
- 输入法与键盘布局属于系统层，不在 `my.*` 中声明。

### 图形化与显示协议

- `my.noDisplay = true` 表示服务器环境：跳过全部图形化相关配置，`my.desktopLayer`、`my.displayProtocol`、两个子层的协议声明、`my.defaultCompositor`、`my.compositors`、`my.loginManager`、`my.displayScale`、`provide.my.x11Monitor`、`provide.my.displayBindings` 都不参与求值，也不作为必填项。
- `my.noDisplay = false` 时 `my.desktopLayer` 必填，启用的合成器须共同声明同一个非 `auto` 协议，登录管理器单独声明自己的协议。
- `my.displayProtocol = "auto"` 是默认值，允许两个子层使用不同协议。子层声明 `wayland` 或 `x11` 以外的值时发出 `Unknown display protocol, use on your own risk.` 警告，但不因此阻止求值；此时主机必须使用 `auto`。子层声明 `auto` 则报错：`'auto' can be only declared in config.my.displayProtocol.`
- 主机指定 `wayland` 或 `x11` 时，两个子层必须都声明对应协议。合成器不匹配时报错 `Host require <protocol> display protocol.`；登录管理器不匹配时报错 `Set config.my.displayProtocol to 'auto' to allow different display protocol with Compositor Layer.`。
- 所选桌面层发布 `provide.my.compositorCandidates` 与 `provide.my.loginManagerCandidates`，定义层拒绝不在对应集合内的所选值。所选项仍必须指向已导入且由条件配置启用的子层。

### 显示器

- `my.displayScale` 是 HiDPI 缩放的全局回退值，输出绑定的 `scale` 为 `null` 时使用它。
- `provide.my.displayBindings` 是以稳定逻辑显示器名称为键的 attrset。主机的每项绑定提供合成器输出选择器、包含刷新率的精确 mode、VRR 能力，以及可选的 `scale` 和 `transform`。`scale` 默认 `null`，此时回退到 `my.displayScale`；`transform` 可取整数 `0`、`90`、`180`、`270`，表示逆时针旋转，默认 `0`。
- 虚拟显示器与物理显示器同等对待，VMware 的 `Virtual-1` 之类输出也走这套配置。
- 主机层还保留像素时钟、GPU 选择及其他未进入绑定的硬件参数。
- Noctalia 的 Niri 与 Umbriel 合成器根据 `provide.my.displayBindings` 分别生成 `niri/outputs.kdl` 与 `umbriel/outputs.toml`。绑定不描述输出位置、主显示器选择、镜像或翻转。
- X11 只有一个会话级 DPI 资源。`provide.my.x11Monitor` 选择一个绑定，用其有效缩放设置 `Xft.dpi`；设为 `null` 时，Home Manager 使用 `my.displayScale`。其它缩放不同的显示器仍使用各自的合成器缩放，X11 应用则全局绑定到所选的参考显示器。

### 桌面层与两个子层

- 每个图形启动目标从 `modules/desktop/implementations.nix` 选择且仅选择一个实现，并设置 `my.desktopLayer`。可选主机扩展放在 `hosts/<host>/desktop/<name>/default.nix`。无显示主机两者均不导入。
- 主机将 `my.desktop` 静态传给 `modules/desktop/selection.nix`。选择器按此声明导入基础桌面，所有启动目标中的 `config.my.desktop` 都保留该值。多桌面模式要求 `my.enabledDesktopLists` 包含基础桌面及至少一个其他桌面，不得重复。生成的引导配置以基础桌面为首，其余桌面按列表顺序排列。
- 仅显式设置 `my.multipleDesktops = false` 才回退到基础桌面。显卡选项由主机决定，没有显卡选择器时单桌面不生成特化。两种模式均不改变 `my.compositors`。切换桌面的直接特化先按路径禁用继承的桌面实现和扩展，再导入对应的新模块。子配置不再发布菜单。
- 桌面层内部提供两个子层目录：`compositor/` 与 `login-manager/`。两者是桌面层的子层，不能作为顶层独立层，也不能跨桌面层复用。
- 子层选择沿用静态导入加条件配置：桌面层在 `imports` 里导入全部子层实现，用 `mkIf` 启用 `my.compositors` 中的各个合成器和 `my.loginManager` 指定的登录管理器。`imports` 求值早于 `config`，不能读取 `my.*`。

### 昼夜位置

- `my.solarLocation.latitude` 与 `my.solarLocation.longitude` 默认为 `null`，不做自动定位；如果声明，必须同时提供两个坐标。
- 未声明坐标不得阻塞求值、构建或运行。桌面层与登录管理器必须提供无坐标回退，默认使用深色；声明坐标后才启用日出日落切换。已有运行时设置仍可能覆盖声明的主题默认值。

## 分层定义与交叉引用

以下各节给出每层的模块路径、职责与交叉引用。

### 抽象配置模块 config & 定义层

- 模块路径：`definition/`，入口为 `definition/default.nix`，离线选项校验位于 `definition/tests/`。
- 职责：集中定义 `my.*` 和目前的 `provide.my.*` 选项、默认值与断言，供其它层使用。
- 交叉引用：该层只提供选项定义，不向其它层提供配置声明，也不导入系统层模块；主机显式导入其入口模块。

### 机器层 Host Layer

- 模块路径：`hosts/<config.my.hostname>/`。
- 职责：在这里定义主机的硬件、网络、外设等物理级信息。
- 交叉引用：该层可提供的声明：User Layer（用户层）、Desktop Layer（桌面层，别名 desktopLayer）、System Layer（系统层）、Home Layer 以及其他未来扩展。
- 声明位置：用户层声明可由 `hosts/<host>/users/<username>.nix` 提供；桌面层的设备差异放在 `hosts/<host>/desktop/<name>/`。
- 实现约束：目录名即 `my.hostname`。对于包含 `default.nix` 的目录，`flake-file.nix` 先读取 `meta.nix`，按 `system` 筛选后才加载主机模块。`nixpkgs.hostPlatform` 默认为目标平台。模块选择用静态 `let` 绑定，不能用 `config.my.*`。

### 系统层 System Layer

- 模块路径：`modules/system/`。
- 职责：在这里定义操作系统的核心模块和运行所需基本信息，对所有用户和桌面环境都生效。
- 交叉引用：该层可提供的声明：User Layer（用户层）。
- 结构：用户创建在 `modules/system/users.nix`，Home Manager 接线在 `modules/core.nix`。
- 实现约束：桌面无关的 Home Manager 接线放在 `modules/core.nix` 的 `home-manager.users.<name>.imports`，桌面专属模块不得写进这里。

### 引导加载器层 Bootloader Layer

- 模块路径：`modules/system/bootloader/`，是系统层的子层。主机导入此入口并设置 `my.bootloader`。两种实现均静态导入，只启用所选安装器。
- 主机负责磁盘与固件限制、EFI 分区挂载点、设备树、额外 EFI 资源和可启动组合。引导加载器不导入桌面、不选择登录管理器，也不修改渲染设备。
- 桌面选择器从同一组选择生成直接特化和 `provide.my.bootProfiles`。只有一个启动目标时清单为空。没有显卡选择时，每个桌面只提供一个 `gpu = null` 的变体。`specialisation = null` 独立表示基础系统，在非空清单中只能出现一次，且必须位于第一个桌面下。
- 两种引导器共用非空清单校验。桌面标识不能重复，同一桌面内的显卡选项也不能重复。每个直接特化必须且只能出现在其实际桌面下一次。主机校验设备分配。登录会话不增加启动目标。
- systemd-boot 使用原生世代菜单。GRUB 只显示有多个候选项的选择层。单桌面时显卡项直接放在顶层。多桌面时每个桌面可以直接启动，也可以展开显卡子菜单。倒计时结束后，GRUB 逐层进入默认项，不单独生成重复的快捷入口。保留原生恢复入口和历史世代菜单。
- 每层只接受当前可用的标识，偏好无效时回到该层首项。正常启动时，仅在启用多个桌面时记忆桌面，仅在当前桌面提供多张显卡时记忆显卡。关闭某层选择会保留此前的偏好。单次启动、原生恢复和历史世代不保存偏好。偏好写入失败不能阻止所选启动命令继续执行。
- GRUB 根据解析后的 `init` 路径逐一匹配原生 Linux 启动项。匹配不完整或语法检查失败时中止替换，保留刚生成的原生菜单。
- 切换安装器不得删除旧的 EFI 引导程序、菜单或固件启动项。EFI GRUB 不接管可移动设备回退路径，也不改写 NVRAM。选择安装器不等于选择固件启动目标。迁移前应独立保留一份已验证可用的系统闭包，避免世代垃圾清理使旧入口失效。

### Home Layer

- 模块路径：`modules/home/`。
- 职责：是 Home Manager 的集成和二次抽象。
- 交叉引用：路径下声明 User Layer（用户层），但与其保持独立；User Layer 不是 Home Layer 的子层。
- 结构：`modules/home/default.nix` 导入 `./defaults/*` 与 `./${username}/*`，`./defaults/` 是共享部分。
- 共享图形默认安装 Dolphin 和 Kate。`modules/home/defaults/xdg.nix` 统一管理它们的 MIME 关联和 `text/html` 的 Chrome 例外；`file-manager.nix` 与 `text-editor.nix` 只安装软件包。无显示用户不启用 MIME 管理。
- 实现约束：只放桌面无关的 Home 配置；桌面专属的 Home Manager 模块由桌面层或合成器层通过 `home-manager.sharedModules` 挂载，否则切换桌面后会残留旧桌面的服务与激活步骤。

### User Layer

- 模块路径：`modules/home/<config.my.username>`。
- 职责：是用户自己的个性化和偏好配置模块。
- 交叉引用：无，只能导入其他层的声明。
- 实现约束：用户层不能反向被系统层或桌面层依赖；多个用户各自独立，互不读取对方配置。

### 桌面环境层（简称桌面层） Desktop Layer / config.my.desktopLayer

- 模块路径：`modules/desktop/`。
- 职责：定义最终面向用户的图形化桌面环境效果和体验。该层提供的两个子层各自声明所使用的显示协议。
- 交叉引用：该层可提供的声明：System Layer（系统层）、Home Layer；该层需要提供的子层：LoginManager Layer（登录管理器层）、Compositor Layer（显示合成器层）。
- 实现约束：桌面专属的 Home Manager 配置通过 `home-manager.sharedModules` 挂载；实现入口断言 `my.desktopLayer == baseNameOf ./.`；`definition/default.nix` 用 `provide.my.desktopImplementationLoaded` 兜底断言至少加载一个桌面实现；启动目标不得继承其他桌面的 Home Manager 模块。桌面专属输入放在 `modules/desktop/<name>/input.nix`，在输入清单中显式列出。

### 登录管理器层 LoginManager Layer / config.my.loginManager

- 模块路径：`modules/desktop/<config.my.desktopLayer>/login-manager`。
- 职责：提供登录管理器定义和配置。
- 交叉引用：是桌面层的子层；该层可提供的声明：System Layer（系统层，提供必要的导出，因为登录管理器需要以系统级权限运行）。
- 实现约束：实现按 `my.loginManager` 条件启用，并声明 `provide.my.loginManagerDisplayProtocol`；默认值与候选集合由所属桌面层给出；子系统逃生通道等运行约束随层内实现记录。

### 显示合成器层 Compositor Layer / config.my.compositors

- 模块路径：`modules/desktop/<config.my.desktopLayer>/compositor`。
- 职责：提供显示合成器定义、配置和功能。
- 交叉引用：是桌面层的子层；该层可提供的声明：System Layer（系统层）、Home Layer。
- 实现约束：每个合成器一个目录，`system.nix` 装系统级配置，`home.nix` 经 `home-manager.sharedModules` 装 Home 级配置。各启用的合成器声明 `provide.my.compositorDisplayProtocol`，并使用各自的标准配置路径。会话专属门户路由跟随实际登录的合成器，不跟随 `my.defaultCompositor`。

### 可选功能层（简称可选层） Optional Layer

- 模块路径：`modules/optional/`。
- 职责：提供组合好的特定功能声明集，比如游戏优化、设备互联、生物认证等。
- 交叉引用：实际由上游模块决定，该抽象层只是组合上游导出的模块。
- 实现约束：不新增抽象选项，不改变上游语义。可选层模块必须通过 `utils/optional_import.nix` 中的 `optionalImports` 导入，该辅助函数保留存在的路径，跳过缺失路径并发出警告；不得直接导入可选层模块。

### 补丁层 Patch Layer

- 模块路径：`patches/`。
- 职责：给上游缺失的功能或存在的 bug 打 Git 补丁。
- 交叉引用：不适用。
- 实现约束：补丁不声明层，只被 overlay 或层内 `overrideAttrs` 引用；引用点与移除条件由 `MAINTENANCE.md` 记录。

### 应用程序层 Applications Layer

- 模块路径：`apps/`。
- 职责：配置来自 nixpkgs 或外部的 nix flake 应用程序模块，并为 Home Layer 和用户层、系统层提供安装。
- 交叉引用：实际由上游决定，除非有特殊的自定义配置覆盖或改造，在这种情况下，该层可提供的声明：System Layer（系统层）、Home Layer。
- 实现约束：只做安装与配置，不承载桌面或用户偏好；同一个应用只在一个层里声明归属。应用模块属于可选模块，必须通过 `utils/optional_import.nix` 中的 `optionalImports` 导入，该辅助函数保留存在的路径，跳过缺失路径并发出警告；不得直接导入应用模块。应用及类别专属输入（包括软件源和 overlay）放在 `apps/<name>/input.nix`，在共享或平台清单中列出。声明输入不等于安装应用，应在引用输入之前排除不支持该平台的软件包和模块。系统级基础软件包继续由 `modules/system/packages.nix` 管理，共享 Home 包清单不再重复声明。

## 交叉引用矩阵

| 提供方 | 可向哪些层提供声明 |
|---|---|
| 抽象配置模块 config & 定义层 | 不提供配置声明，只定义选项与默认值 |
| 机器层 | User Layer、Desktop Layer、System Layer、Home Layer、未来扩展 |
| 系统层 | User Layer |
| Home Layer | 声明 User Layer 的挂载点，不反向依赖 User Layer |
| User Layer | 无 |
| 桌面环境层 | System Layer、Home Layer；必须提供 LoginManager Layer 与 Compositor Layer；两个子层各自声明显示协议 |
| 登录管理器层 | System Layer |
| 显示合成器层 | System Layer、Home Layer |
| 可选功能层 | 由上游模块决定 |
| 补丁层 | 不适用 |
| 应用程序层 | 由上游决定；自定义覆盖时提供 System Layer 与 Home Layer |

## 接线机制

- Nix 在模块求值前解析字面量输入。根目录 `inputs.nix` 合并共享声明、共享片段和 `platforms/<system>/inputs.nix` 列出的附加片段，拒绝重名输入。`input.nix` 放在所属目录中，不做隐式扫描。
- 两个 flake 共用 `flake-file.nix` 与 `outputs.nix`，不引入 flake-parts。目标平台决定生成文件的位置和可选主机。运行 `write-flake` 或 `check-flake-file` 的机器可以是任一受支持的平台。修改共享声明后，按 [MAINTENANCE.zh.md](MAINTENANCE.zh.md) 的步骤重新生成两个入口。
- 系统级声明：机器层用 `imports` 导入目标层的系统模块。
- Home 级声明：`modules/core.nix` 的 `home-manager.users.<name>.imports` 负责桌面无关的部分；桌面层与合成器层用 `home-manager.sharedModules` 挂载自己的 Home 模块。
- 参数注入：`flake-file.nix` 中的输出函数通过 `specialArgs` 注入 `hostname` 与 `inputs`；`modules/core.nix` 通过 `home-manager.extraSpecialArgs` 注入 `hostname`、`fileManager`、`locale`、`noDisplay`、`x11DisplayScale`、`solarLocation` 等；每个受管用户各自通过 `_module.args.username` 注入用户名。
- 静态求值：`imports` 早于 `config`，所有层与子层的选择都用静态导入加 `mkIf`，不用 `config.my.*` 拼路径。
- 禁止跨层泄漏：桌面专属的 Home Manager 模块与激活步骤不能写进 `modules/core.nix`，否则切换桌面后仍会生效。

## 校验与推导规则

以下规则在定义层与各层实现中落实为断言或配置逻辑：

1. `my.hostname` 与 `hosts/` 目录名一致，且是至多 63 个字符的单个小写 DNS 标签，只含字母、数字和连字符，不以连字符开头或结尾，且不是 `localhost`。
2. `my.username` 属于归一化后的 `my.userlist`。`my.username` 与 `my.userlist` 的每个条目均为 1 到 32 个字符，只含小写字母、数字、下划线或连字符，且不以数字或连字符开头；`root` 被拒绝。
3. `my.userlist` 为空时归一化为 `[ my.username ]`；用户组固定为 `users`。
4. `my.noDisplay = false` 时 `my.desktopLayer` 必须有值，且对应桌面实现必须被导入。
5. `my.noDisplay = false` 时，两个子层均须声明非 `auto` 的协议；主机协议非 `auto` 时两者必须匹配主机，未知协议仅在 `auto` 下允许并发出警告。
6. `my.noDisplay = false` 时，`my.compositors` 必须包含默认合成器，不能重复，且所有成员都属于该桌面的候选集合。`my.loginManager` 也必须在对应的候选集合内。
7. `my.noDisplay = true` 时跳过全部图形化配置，相关选项不参与求值，也不作为必填项。
8. `my.timeZone` 按「显式值、`zh_CN` 推导、系统默认值」的顺序求值。
9. `my.solarLocation` 可省略，纬度与经度必须同时存在或同时缺省；依赖位置的模块必须提供无坐标回退。
10. 桌面实现断言 `my.desktopLayer == baseNameOf ./`，并由 `provide.my.desktopImplementationLoaded` 兜底，避免声明与加载不一致或漏导入。
11. `my.admins` 与 `my.inputAccessUsers` 必须包含 `my.username`，且所有条目必须来自归一化后的 `my.userlist`。

## 边界：不属于 my.* 的内容

- 硬件描述、外设、内核参数、网络接口、磁盘布局等机器相关声明：放在机器层。
- 输入法、键盘布局：属于系统层，按现有方式声明。
- 显示器物理参数与合成器输出配置：属于机器层或桌面层。`provide.my.displayBindings` 承载逐显示器缩放、旋转、输出选择器、精确 mode 与 VRR 能力，主机层还保留像素时钟、GPU 选择及其他硬件参数。
- 合成器与登录管理器的实现细节：收敛在对应子层，不向上暴露为可跨桌面组合的选项。
- 应用安装清单：属于应用程序层；迁移完成前暂留现有包模块。
- 图形设置写入的运行时状态：不属于任何层，也不纳入声明式配置。

## 重命名、新增与保留

| 现有 | 目标 | 处理 |
|---|---|---|
| `my.hostname` | `my.hostname` | 保留 |
| `my.username` | `my.username` | 保留 |
| `my.desktop` | `my.desktop` 与 `my.desktopLayer` | 分别表示主机基础桌面和当前启动目标的桌面，不是别名 |
| `my.noctalia.compositor` | `my.compositor` | 上收为通用选项，候选集合留在 Noctalia 层 |
| `my.noctalia.loginManager` | `my.loginManager` | 同上 |
| `my.displayScale` | `my.displayScale` | 保留，作为绑定未显式指定缩放时的回退值 |
| `my.solarLocation` | `my.solarLocation` | 保留 |
| `my.desktopImplementationLoaded` | `provide.my.desktopImplementationLoaded` | 迁移为内部标志，用于兜底断言 |
| 无 | `my.userlist` | 新增，系统层消费 |
| 无 | `my.admins` | 新增，用于显式管理员授权 |
| 无 | `my.inputAccessUsers` | 新增，用于显式图形输入设备授权 |
| 无 | `my.locale` | 新增，系统层消费 |
| 无 | `my.timeZone` | 新增，系统层消费 |
| 无 | `my.displayProtocol` | 新增主机协议策略，两个子层分别声明实际协议 |
| 无 | `my.noDisplay` | 新增，作为图形化模块的统一开关 |
| 无 | `provide.my.compositorCandidates` 与 `provide.my.loginManagerCandidates` | 新增由桌面层提供的内部候选集合 |
| 无 | `provide.my.x11Monitor` | 新增会话级 X11 DPI 的显式参考显示器 |
| 无 | `provide.my.displayBindings` | 新增主机到合成器的输出绑定，并包含可选的缩放与旋转 |
| `modules/home/defaults/` | Home Layer 共享部分 | 保留 |
| `modules/home/<user>/` | User Layer | 保留，多用户时按用户复制 |
| 分散的应用 packages 模块 | `apps/` 应用程序层 | 迁移目标；系统级基础软件包保留在系统层 |

## 待定问题

- 应用程序层与桌面层、用户层包清单的边界，以及同一个应用由多层声明时的去重规则。
