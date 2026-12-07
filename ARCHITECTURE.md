# 架构

本文档记录系统的目标架构与重构方向。部分设计已逐步落地，其余仍是后续迁移目标。

## 设计目标

- 部署以单台机器为基本单位：一台机器对应 `hosts/<hostname>/` 下的一套完整配置，多机之间通过相同模块复用，差异集中在主机目录。
- 机器识别单元是 `my.hostname`。单台机器上其它可复现的部分（用户、本地化、桌面、显示器策略）围绕它组织；换机器等于换一份主机目录，不修改共享模块。
- `my.*` 只承载识别信息与跨主机共享的策略。硬件、外设、内核、网络接口等机器相关声明放在主机层 `hosts/<hostname>/`，不进入 `my.*`。
- 选项名区分大小写，统一使用 camelCase（如 `noDisplay`、`desktopLayer`、`userlist`）。

## 部署单元与机器识别

`flake.nix` 枚举 `hosts/` 下的目录，目录名即主机名，经 `specialArgs` 注入为 `hostname`。`hosts/<hostname>/default.nix` 中的 `my.hostname` 必须与该目录名一致；一致性由断言保证，避免出现「声明一个主机名、实际部署到另一个目录」的配置。

目录名天然唯一，因此 `my.hostname` 的唯一性由 `hosts/` 的枚举保证，不需要额外的全局注册表。

模块选择沿用现有机制：`imports` 在 `config` 之前求值，桌面实现由 host 文件顶部的 `let` 绑定决定，`my.*` 只供 `mkIf`、断言与配置内容使用，不参与 `imports` 选择。

## config.my 选项

以下为 `my.*` 的完整要求。`my.solarLocation` 使用嵌套结构，其余为顶层选项。

| 选项 | 类型 | 默认 | 必填 | 说明 |
|---|---|---|---|---|
| `my.hostname` | string | 无 | 是 | 主机设备名称，唯一，必须与 `hosts/<hostname>/` 目录名一致 |
| `my.username` | string | 无 | 是 | 主用户名，不允许为 `root` |
| `my.userlist` | list of string | `[ ]` | 否 | 主机上创建的全部自定义用户；空列表视为 `[ my.username ]`，必须包含 `my.username` |
| `my.locale` | string | `en_US.UTF-8` | 否 | 系统区域设置；中文环境改为 `zh_CN.UTF-8` |
| `my.timeZone` | string | 空 | 否 | 系统时区；未配置时由系统自动识别，并受 `my.locale` 影响（见下文） |
| `my.noDisplay` | bool | `false` | 否 | 服务器模式开关；为 `true` 时忽略全部图形化配置 |
| `my.displayScale` | float | `1.0` | 否 | 显示器 HiDPI 缩放，作为 `my.displayMonitors` 的全局默认值 |
| `my.displayMonitors` | attrset | `{ }` | 否 | 主机全部显示器及其配置；未配置的项由下游自动识别，结构尚未定义 |
| `my.desktopLayer` | string | 无 | 条件必填 | 桌面环境层；`my.noDisplay = false` 时必填 |
| `my.loginManager` | string | 无 | 否 | 登录管理器（Greeter、SDDM 等），缺失时用桌面层提供的默认值 |
| `my.solarLocation.latitude` | float 或 null | `null` | 否 | 昼夜识别纬度；与经度同时设置或同时省略 |
| `my.solarLocation.longitude` | float 或 null | `null` | 否 | 昼夜识别经度；与纬度同时设置或同时省略 |

### 用户

- `my.userlist` 只列主机上由本配置创建的自定义用户。第三方程序自己创建或要求的用户、系统内置用户不在此列。
- 要求 `my.username` 属于 `my.userlist`；列表为空时按 `[ my.username ]` 处理。
- 如果 `my.userlist` 的某个元素与第三方程序创建或要求的用户名重复，行为未定义。代码不做重名检查，复用者应在部署前自行核对，避免与已有用户冲突。
- 用户组固定为 `users`，不提供配置项。其他人复用本配置时如果有改组需求，只能自行修改代码。

### 本地化与时区

- `my.locale` 采用 `language_REGION.encoding` 形式，默认 `en_US.UTF-8`。
- `my.timeZone` 的解析顺序：显式配置优先；未配置且 `my.locale = "zh_CN.UTF-8"` 时推导为 `Asia/Shanghai`；其余情况交给系统自动识别。
- 输入法与键盘布局属于系统模块，不在 `my.*` 中声明。

### 图形化开关

- `my.noDisplay = true` 表示服务器环境：忽略所有图形化相关配置，`my.desktopLayer`、`my.loginManager`、`my.displayScale`、`my.displayMonitors` 均不参与求值，也不作为必填项。
- `my.noDisplay = false` 时，`my.desktopLayer` 必填。

### 显示器

- `my.displayScale` 是 HiDPI 缩放的全局默认值，未在 `my.displayMonitors` 中单独指定缩放的显示器使用它。
- `my.displayMonitors` 的字典结构尚未定义，因此当前默认值为空字典。未配置的项由下游（桌面层或自动识别逻辑）补充，不在架构层预设字段名。

### 桌面环境层与登录管理器

- `my.desktopLayer` 指向 `modules/desktop/<name>/` 下的桌面环境实现，例如合并后的 `noctalia` 层。
- 显示协议与合成器配置必须集成在桌面环境层内部，不能作为独立的合成器层单独提供。一个 `my.desktopLayer` 值对应一套完整可用的桌面。
- `my.loginManager` 由桌面环境层支持；不同层可提供不同的默认登录管理器。该选项只选择层内已支持的方案，不能引入层外的实现。
- Noctalia 层已实现内部选择：`my.noctalia.compositor` 支持 `umbriel`（默认）和 `niri`，`my.noctalia.loginManager` 支持 `noctalia-greeter`（默认）和 `dux-greeter`。这两个是当前层内部选项，不等同于尚未实现的通用 `my.loginManager`。

### 昼夜位置

- `my.solarLocation.latitude` 与 `my.solarLocation.longitude` 默认为 `null`，不做自动定位；如果声明，必须同时提供两个坐标。
- 未声明坐标不得阻塞求值、构建或运行。Noctalia 在这种情况下默认使用深色主题，dux-greeter 的启动外观也使用深色；声明坐标后才启用日出日落切换。已有运行时设置仍可能覆盖声明的主题默认值。

## 校验与推导规则

以下规则在 `modules/system/config.nix` 中实现为断言或配置逻辑：

1. `my.hostname` 与 `hosts/` 目录名一致。
2. `my.username` 不等于 `root`。
3. `my.userlist` 为空时归一化为 `[ my.username ]`；非空时必须包含 `my.username`。
4. `my.noDisplay = false` 时 `my.desktopLayer` 必须有值，且对应的桌面实现必须被导入。
5. `my.noDisplay = true` 时不要求 `my.desktopLayer`，相关配置整体跳过。
6. `my.timeZone` 按「显式值、`zh_CN` 推导、系统自动识别」的顺序求值。
7. `my.solarLocation` 可省略，纬度和经度须同时存在或同时缺省；依赖位置的模块必须提供无坐标回退。

## 边界：不属于 my.* 的内容

- 硬件描述、外设、内核参数、网络接口、磁盘布局等机器相关声明：放在 `hosts/<hostname>/`。
- 输入法、键盘布局：属系统模块，按现有方式声明，不进入 `my.*`。
- 显示器物理参数与合成器输出配置：属于主机层或桌面层内部，`my.displayMonitors` 只承载可复现的策略部分。
- 桌面环境内部的协议与合成器实现细节：收敛在桌面环境层，不向上暴露为可独立组合的选项。

## 与现状的映射

| 现状 | 目标 | 处理 |
|---|---|---|
| `my.username` | `my.username` | 保留 |
| `my.hostname` | `my.hostname` | 保留，增加与目录名一致性断言 |
| `my.desktop` | `my.desktopLayer` | 重命名；合并桌面层后取值可能简化为 `noctalia` |
| `my.displayScale` | `my.displayScale` | 保留 |
| `my.solarLocation` | `my.solarLocation` | 保留，坐标可同时省略，消费方提供回退 |
| `my.desktopImplementationLoaded` | 同上 | 保留为内部标志，用于「至少加载一个桌面实现」的兜底断言 |
| 无 | `my.userlist` | 新增，`modules/system/users.nix` 消费 |
| 无 | `my.locale` | 新增，`modules/system/i18n.nix` 消费 |
| 无 | `my.timeZone` | 新增，`modules/system/i18n.nix` 消费 |
| 无 | `my.noDisplay` | 新增，作为图形化模块的统一开关 |
| 无 | `my.displayMonitors` | 新增，结构待定，先接受空字典 |

迁移分步进行，每一步都保证现有两台主机可求值：

1. 在 `modules/system/config.nix` 增加新选项与断言，默认值保持现有行为，不改动消费方。
2. 两台主机的 `hosts/<hostname>/default.nix` 补齐 `userlist`、`locale`、`timeZone`、`noDisplay`、`displayMonitors`。
3. 逐个模块消费新选项：用户、本地化、图形化开关，最后才是显示器。
4. 将 `my.desktop` 重命名为 `my.desktopLayer`，同步文档与断言。

## 待定问题

- `my.displayMonitors` 的字典结构：键与值的字段尚未确定，暂不实现。
- `my.loginManager` 的候选清单与各桌面层的默认值声明方式。
- 用户组固定为 `users`，其他复用者改组的成本由用户自行承担，暂不提供配置项。
- `my.hostname`、`my.username` 等字符串值的合法性校验（字符集、大小写、保留名等）暂不实现，用户需要自行检查。
