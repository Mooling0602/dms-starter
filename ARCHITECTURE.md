# 架构

本文档定义系统的目标架构：配置按固定模块路径分层，机器相关的抽象配置收敛到 `config.my.*` 选项，跨层引用只允许沿本文档规定的方向发生。

`config.my.*` 下文简称 `my.*`，两者等价。选项名区分大小写，统一使用 camelCase（如 `noDisplay`、`desktopLayer`、`userlist`）。

## 设计目标

- 系统安装的唯一识别单元是 `my.hostname`：一台机器对应 `hosts/<my.hostname>/` 下的一套完整配置，多机复用同一套模块，差异集中在主机目录。
- 配置按层组织：每层有固定的模块路径、明确的职责，以及只允许沿本文档声明方向发生的交叉引用。
- 只有 `my.*` 承载抽象配置。硬件、外设、内核、网络接口等机器相关声明留在机器层，不进入 `my.*`。
- 层与层之间只通过选项、`imports` 和 Home Manager 挂载点交互，不依赖目录之外的约定。

## 分层总览

| 层 | 模块路径 |
|---|---|
| 抽象配置模块 config & 定义层 | `modules/system/config.nix` |
| 机器层 Host Layer | `hosts/<config.my.hostname>/` |
| 系统层 System Layer | `modules/system/` |
| Home Layer | `modules/home/` |
| User Layer | `modules/home/<config.my.username>/` |
| 桌面环境层（简称桌面层） Desktop Layer | `modules/desktop/` |
| 登录管理器层 LoginManager Layer | `modules/desktop/<config.my.desktopLayer>/login-manager` |
| 显示合成器层 Compositor Layer | `modules/desktop/<config.my.desktopLayer>/compositor` |
| 可选功能层（简称可选层） Optional Layer | `modules/optional/` |
| 补丁层 Patch Layer | `patches/` |
| 应用程序层 Applications Layer | `apps/` |

不是层的目录：`overlays/` 存放 nixpkgs overlay，`utils/` 存放构建期工具，`scripts/` 存放运维脚本，`tests/` 存放校验，`assets/` 存放资源，`user_profiles/` 存放运行时配置快照。`modules/core.nix` 是全局接线点，不是层。

## config.my 选项

定义层是唯一允许声明 `my.*` 选项的地方，其它层只能读取。下表列出全部选项、定义与类型约束。

| 选项 | 定义 | 类型与默认 |
|---|---|---|
| `config.my.hostname` | 系统安装的唯一识别单元，以主机名为准 | string，无默认，必填 |
| `config.my.username` | 默认的 owner 主用户 | string，无默认，必填 |
| `config.my.userlist` | 在单一 `users` 用户组下支持的多用户列表 | list of string，默认 `[ ]` |
| `config.my.locale` | 语言区域 | string，默认 `en_US.UTF-8` |
| `config.my.timeZone` | 时区 | string，可缺省 |
| `config.my.solarLocation` | 昼夜交替识别用的地理位置 | 嵌套坐标，`latitude` 与 `longitude` 为 float 或 null，但两个元素的类型必须相同，默认都是 null |
| `config.my.noDisplay` | 定义机器是否需要图形化（照顾服务器场景） | bool，默认 `false` |
| `config.my.displayScale` | 定义机器显示器（包含虚拟设备）默认缩放 | float，默认 `1.0` |
| `config.my.displayMonitors` | 定义机器显示器（包含虚拟设备）配置集（适用于多显示器场景，目前字典实际结构未定义） | attrset，默认 `{ }`，结构未定义 |
| `config.my.displayProtocol` | 定义图形化显示协议（桌面层需要支持） | string，取值 `wayland` 或 `x11`，默认值待定 |
| `config.my.desktopLayer` | 定义图形化桌面层 | string，无默认，有图形时必填 |
| `config.my.compositor` | 定义图形化合成器（合成器抽象层是桌面层的子层） | string，缺省时用桌面层默认值 |
| `config.my.loginManager` | 定义图形化登录管理器（登录管理器抽象层是桌面层的子层） | string，缺省时用桌面层默认值 |

### 用户

- 用户组固定为 `users`，作为非程序用户的默认组，不提供配置项，且不随主机改变。第三方程序自己创建或要求的用户、组不受此约束。
- `my.userlist` 支持多用户，`my.username` 是默认的 owner 主用户。
- 约定：`my.userlist` 只列主机上由本配置创建的自定义用户，系统内置用户与第三方程序创建的用户不在此列；列表为空时归一化为 `[ my.username ]`，非空时必须包含 `my.username`。
- 如果 `my.userlist` 的某个元素与第三方程序创建或要求的用户名重复，行为未定义。代码不做重名检查，复用者应在部署前自行核对。
- `my.username` 同时作为 Home Manager 挂载、sudo 规则与 `/run/user` ACL 的主用户；`my.userlist` 中的其它用户各自独立挂载 Home Manager 配置。

### 本地化与时区

- `my.locale` 采用 `language_REGION.encoding` 形式，默认 `en_US.UTF-8`；中文环境改为 `zh_CN.UTF-8`。
- `my.timeZone` 的解析顺序：显式配置优先；未配置且 `my.locale = "zh_CN.UTF-8"` 时推导为 `Asia/Shanghai`；其余情况不做推导，保留系统默认值（NixOS 默认 UTC），需要时由系统层另行启用自动时区机制。
- 输入法与键盘布局属于系统层，不在 `my.*` 中声明。

### 图形化与显示协议

- `my.noDisplay = true` 表示服务器环境：跳过全部图形化相关配置，`my.desktopLayer`、`my.displayProtocol`、`my.compositor`、`my.loginManager`、`my.displayScale`、`my.displayMonitors` 都不参与求值，也不作为必填项。
- `my.noDisplay = false` 时 `my.desktopLayer` 必填，`my.displayProtocol` 必须属于该桌面层支持的协议集合。
- 显示协议只有 `wayland` 与 `x11` 两个取值，桌面层必须支持其中之一。`my.displayProtocol` 的默认值与必填条件待定。

### 显示器

- `my.displayScale` 是 HiDPI 缩放的全局默认值，未在 `my.displayMonitors` 中单独指定缩放的显示器使用它。
- `my.displayMonitors` 的字典结构尚未定义，默认值为空字典。架构层不预设字段名，未配置的项由桌面层或自动识别逻辑补充。
- 虚拟显示器与物理显示器同等对待，VMware 的 `Virtual-1` 之类输出也走这套配置。
- 输出配置的生成属于桌面层职责；机器层可以保留物理参数与设备差异，`my.displayMonitors` 只承载可复现的策略部分。

### 桌面层与两个子层

- `my.desktopLayer` 指向 `modules/desktop/<name>/` 下的桌面层实现。机器层用 `hosts/<host>/desktop/<name>/` 放同层的设备差异。
- 桌面层内部提供两个子层目录：`compositor/` 与 `login-manager/`。两者是桌面层的子层，不能作为顶层独立层，也不能跨桌面层复用。
- 子层选择沿用静态导入加条件配置：桌面层在 `imports` 里导入全部子层实现，用 `mkIf` 按 `my.compositor` 或 `my.loginManager` 决定哪一份生效。`imports` 求值早于 `config`，不能读取 `my.*`。

### 昼夜位置

- `my.solarLocation.latitude` 与 `my.solarLocation.longitude` 默认为 `null`，不做自动定位；如果声明，必须同时提供两个坐标。
- 未声明坐标不得阻塞求值、构建或运行。桌面层与登录管理器必须提供无坐标回退，默认使用深色；声明坐标后才启用日出日落切换。已有运行时设置仍可能覆盖声明的主题默认值。

## 分层定义与交叉引用

以下各节给出每层的模块路径、职责与交叉引用。

### 抽象配置模块 config & 定义层

- 模块路径：`modules/system/config.nix`。与系统层同目录，是否拆出独立目录见待定问题。
- 职责：集中定义 `my.*` 选项、默认值与断言，供其它层读取。
- 交叉引用：该层只提供选项定义，不向其它层提供配置声明。

### 机器层 Host Layer

- 模块路径：`hosts/<config.my.hostname>/`。
- 职责：在这里定义主机的硬件、网络、外设等物理级信息。
- 交叉引用：该层可提供的声明：User Layer（用户层）、Desktop Layer（桌面层，别名 desktopLayer）、System Layer（系统层）、Home Layer 以及其他未来扩展。
- 声明位置：用户层声明可由 `hosts/<host>/users/<username>.nix` 提供；桌面层的设备差异放在 `hosts/<host>/desktop/<name>/`。
- 实现约束：目录名即 `my.hostname`，由 `flake.nix` 枚举 `hosts/` 目录注入，不手工注册；模块选择用 `let` 绑定，不能用 `config.my.*`。

### 系统层 System Layer

- 模块路径：`modules/system/`。
- 职责：在这里定义操作系统的核心模块和运行所需基本信息，对所有用户和桌面环境都生效。
- 交叉引用：该层可提供的声明：User Layer（用户层）。
- 结构：用户创建在 `modules/system/users.nix`，Home Manager 接线在 `modules/core.nix`。
- 实现约束：桌面无关的 Home Manager 接线放在 `modules/core.nix` 的 `home-manager.users.<name>.imports`，桌面专属模块不得写进这里。

### Home Layer

- 模块路径：`modules/home/`。
- 职责：是 Home Manager 的集成和二次抽象。
- 交叉引用：路径下声明 User Layer（用户层），但与其保持独立；User Layer 不是 Home Layer 的子层。
- 结构：`modules/home/default.nix` 导入 `./defaults/*` 与 `./${username}/*`，`./defaults/` 是共享部分。
- 实现约束：只放桌面无关的 Home 配置；桌面专属的 Home Manager 模块由桌面层或合成器层通过 `home-manager.sharedModules` 挂载，否则切换桌面后会残留旧桌面的服务与激活步骤。

### User Layer

- 模块路径：`modules/home/<config.my.username>`。
- 职责：是用户自己的个性化和偏好配置模块。
- 交叉引用：无，只能导入其他层的声明。
- 实现约束：用户层不能反向被系统层或桌面层依赖；多个用户各自独立，互不读取对方配置。

### 桌面环境层（简称桌面层） Desktop Layer / config.my.desktopLayer

- 模块路径：`modules/desktop/`。
- 职责：定义最终面向用户的图形化桌面环境效果和体验。该层提供的两个子层必须从 wayland 和 x11 中声明至少其中一个支持的显示协议。
- 交叉引用：该层可提供的声明：System Layer（系统层）；该层需要提供的子层：LoginManager Layer（登录管理器层）、Compositor Layer（显示合成器层）。
- 实现约束：实现入口断言 `my.desktopLayer == baseNameOf ./`；`modules/system/config.nix` 用 `my.desktopImplementationLoaded` 兜底断言至少加载一个桌面实现；切换桌面只改机器层文件顶部的 `let` 绑定。

### 登录管理器层 LoginManager Layer / config.my.loginManager

- 模块路径：`modules/desktop/<config.my.desktopLayer>/login-manager`。
- 职责：提供登录管理器定义和配置。
- 交叉引用：是桌面层的子层；该层可提供的声明：System Layer（系统层，提供必要的导出，因为登录管理器需要以系统级权限运行）。
- 实现约束：实现按 `my.loginManager` 条件启用；默认值与候选集合由所属桌面层给出；子系统逃生通道等运行约束随层内实现记录。

### 显示合成器层 Compositor Layer / config.my.compositor

- 模块路径：`modules/desktop/<config.my.desktopLayer>/compositor`。
- 职责：提供显示合成器定义、配置和功能。
- 交叉引用：是桌面层的子层；该层可提供的声明：System Layer（系统层）、Home Layer。
- 实现约束：每个合成器一个目录，`system.nix` 装系统级配置，`home.nix` 经 `home-manager.sharedModules` 装 Home 级配置；协议与门户差异随合成器走；实现按 `my.compositor` 条件启用。

### 可选功能层（简称可选层） Optional Layer

- 模块路径：`modules/optional/`。
- 职责：提供组合好的特定功能声明集，比如游戏优化、设备互联、生物认证等。
- 交叉引用：实际由上游模块决定，该抽象层只是组合上游导出的模块。
- 实现约束：不新增抽象选项，不改变上游语义。

### 补丁层 Patch Layer

- 模块路径：`patches/`。
- 职责：给上游缺失的功能或存在的 bug 打 Git 补丁。
- 交叉引用：不适用。
- 实现约束：补丁不声明层，只被 overlay 或层内 `overrideAttrs` 引用；引用点与移除条件由 `MAINTENANCE.md` 记录。

### 应用程序层 Applications Layer

- 模块路径：`apps/`。
- 职责：配置来自 nixpkgs 或外部的 nix flake 应用程序模块，并为 Home Layer 和用户层、系统层提供安装。
- 交叉引用：实际由上游决定，除非有特殊的自定义配置覆盖或改造，在这种情况下，该层可提供的声明：System Layer（系统层）、Home Layer。
- 实现约束：只做安装与配置，不承载桌面或用户偏好；同一个应用只在一个层里声明归属。

## 交叉引用矩阵

| 提供方 | 可向哪些层提供声明 |
|---|---|
| 抽象配置模块 config & 定义层 | 不提供配置声明，只定义选项与默认值 |
| 机器层 | User Layer、Desktop Layer、System Layer、Home Layer、未来扩展 |
| 系统层 | User Layer |
| Home Layer | 声明 User Layer 的挂载点，不反向依赖 User Layer |
| User Layer | 无 |
| 桌面环境层 | System Layer；必须提供 LoginManager Layer 与 Compositor Layer；必须声明支持的显示协议 |
| 登录管理器层 | System Layer |
| 显示合成器层 | System Layer、Home Layer |
| 可选功能层 | 由上游模块决定 |
| 补丁层 | 不适用 |
| 应用程序层 | 由上游决定；自定义覆盖时提供 System Layer 与 Home Layer |

## 接线机制

- 系统级声明：机器层用 `imports` 导入目标层的系统模块。
- Home 级声明：`modules/core.nix` 的 `home-manager.users.<name>.imports` 负责桌面无关的部分；桌面层与合成器层用 `home-manager.sharedModules` 挂载自己的 Home 模块。
- 参数注入：`flake.nix` 通过 `specialArgs` 注入 `hostname` 与 `inputs`；`modules/core.nix` 通过 `home-manager.extraSpecialArgs` 注入 `username`、`displayScale`、`solarLocation` 等。
- 静态求值：`imports` 早于 `config`，所有层与子层的选择都用静态导入加 `mkIf`，不用 `config.my.*` 拼路径。
- 禁止跨层泄漏：桌面专属的 Home Manager 模块与激活步骤不能写进 `modules/core.nix`，否则切换桌面后仍会生效。

## 校验与推导规则

以下规则在定义层与各层实现中落实为断言或配置逻辑：

1. `my.hostname` 与 `hosts/` 目录名一致。
2. `my.username` 不等于 `root`，且属于归一化后的 `my.userlist`。
3. `my.userlist` 为空时归一化为 `[ my.username ]`；用户组固定为 `users`。
4. `my.noDisplay = false` 时 `my.desktopLayer` 必须有值，且对应桌面实现必须被导入。
5. `my.noDisplay = false` 时 `my.displayProtocol` 必须属于所选桌面层支持的协议集合。
6. `my.noDisplay = false` 时，若设置了 `my.compositor` 或 `my.loginManager`，取值必须属于该桌面层提供的子层集合。
7. `my.noDisplay = true` 时跳过全部图形化配置，相关选项不参与求值，也不作为必填项。
8. `my.timeZone` 按「显式值、`zh_CN` 推导、系统默认值」的顺序求值。
9. `my.solarLocation` 可省略，纬度与经度必须同时存在或同时缺省；依赖位置的模块必须提供无坐标回退。
10. 桌面实现断言 `my.desktopLayer == baseNameOf ./`，并由 `my.desktopImplementationLoaded` 兜底，避免声明与加载不一致或漏导入。

## 边界：不属于 my.* 的内容

- 硬件描述、外设、内核参数、网络接口、磁盘布局等机器相关声明：放在机器层。
- 输入法、键盘布局：属于系统层，按现有方式声明。
- 显示器物理参数与合成器输出配置：属于机器层或桌面层，`my.displayMonitors` 只承载可复现的策略部分。
- 合成器与登录管理器的实现细节：收敛在对应子层，不向上暴露为可跨桌面组合的选项。
- 应用安装清单：属于应用程序层；迁移完成前暂留现有包模块。
- 图形设置写入的运行时状态：不属于任何层，也不纳入声明式配置。

## 重命名、新增与保留

| 现有 | 目标 | 处理 |
|---|---|---|
| `my.hostname` | `my.hostname` | 保留 |
| `my.username` | `my.username` | 保留 |
| `my.desktop` | `my.desktopLayer` | 重命名，同步断言、机器层文件与文档 |
| `my.noctalia.compositor` | `my.compositor` | 上收为通用选项，候选集合留在 Noctalia 层 |
| `my.noctalia.loginManager` | `my.loginManager` | 同上 |
| `my.displayScale` | `my.displayScale` | 保留，作为 `my.displayMonitors` 的默认值 |
| `my.solarLocation` | `my.solarLocation` | 保留 |
| `my.desktopImplementationLoaded` | 同名 | 保留为内部标志，用于兜底断言 |
| 无 | `my.userlist` | 新增，系统层消费 |
| 无 | `my.locale` | 新增，系统层消费 |
| 无 | `my.timeZone` | 新增，系统层消费 |
| 无 | `my.displayProtocol` | 新增，由桌面层声明支持集合 |
| 无 | `my.noDisplay` | 新增，作为图形化模块的统一开关 |
| 无 | `my.displayMonitors` | 新增，结构待定，先接受空字典 |
| `modules/home/defaults/` | Home Layer 共享部分 | 保留 |
| `modules/home/<user>/` | User Layer | 保留，多用户时按用户复制 |
| 分散的 packages 模块 | `apps/` 应用程序层 | 迁移目标 |

## 待定问题

- `my.displayMonitors` 的字典结构：键、值字段、多显示器标识都尚未确定，暂不实现。
- `my.displayProtocol` 的默认值与必填条件：显示协议只有 `wayland` 与 `x11` 两个取值，桌面层必须支持其中之一。
- `my.compositor` 与 `my.loginManager` 的候选集合如何由桌面层导出，以及在不固定 enum 的前提下如何实现断言。
- 抽象配置模块是否从 `modules/system/` 拆成独立目录，以及拆出后与系统层的导入顺序。
- 应用程序层与桌面层、用户层包清单的边界，以及同一个应用由多层声明时的去重规则。
- 多用户下 Home Manager 与 owner 主用户之外的权限策略。
- `my.hostname`、`my.username` 等字符串值的合法性校验（字符集、大小写、保留名等）暂不实现，用户需要自行检查。
