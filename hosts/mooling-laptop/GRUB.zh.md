# 笔记本 GRUB 试启动与恢复方案

[English](GRUB.md) | [引导器选择](boot.nix) | [测试命令](../../MAINTENANCE.zh.md#笔记本引导加载器迁移与-grub-组合菜单)

在同一个 EFI 系统分区（ESP）上保留两个独立的 UEFI 启动项。固件直接启动 GRUB，或通过 Linux Boot Manager 进入原 systemd-boot 菜单。两套菜单互不引用。保持安全启动关闭，除经批准的启动项和启动顺序外，不改其他固件设置，不动分区、外盘或数据迁移救援环境。本方案不授权创建垃圾回收根、写入 ESP 或 NVRAM、更改系统 profile 或重启。

## 2027 年 1 月 2 日检查结果，代码版本 `020233b`

| 检查项 | 结果 |
| --- | --- |
| 固件 | 安全启动已关闭。当前和首选启动项均为 `0001`，即 Linux Boot Manager，使用 systemd-boot 262.2。没有 GRUB 固件项、待执行的 `BootNext` 或覆盖默认项的加载器变量。不能假设编号固定。 |
| 系统 | 第 94 代 Noctalia Intel，Store 前缀 `vpam662w`。已启动系统、运行系统、系统 profile 和当前选中的默认入口一致。菜单倒计时 5 秒。 |
| 内盘 | `/boot` 挂载于 `nvme0n1p1` 的 1 GiB FAT ESP。`nvme0n1p3` 上的 Btrfs 子卷 `/@`、`/@nix`、`/@data` 分别挂载到 `/`、`/nix` 和 `/data`。恢复前用 PARTUUID 重新识别分区。 |
| 菜单 | 第 87 至 94 代在磁盘上有 20 个与系统目标匹配的 NixOS 入口。另一个救援入口使用独立闭包。仅由加载器报告的 4 条记录和进入固件的操作不属于磁盘上的额外系统。按实际存储布局和已验证闭包选择恢复目标，不设世代编号下限。 |
| 候选配置 | 仅求值，尚未构建或安装笔记本候选系统。EFI GRUB 2.14，`nodev`，`copyKernels = true`，最多 10 代，不探测其他系统，不使用可移动设备安装模式，不写 NVRAM。未发现已有 GRUB 目录或厂商引导文件。 |
| 空间 | 可用 1,010,556,928 字节（963.74 MiB）。20 个现有目标和 4 个候选目标共用一对 Linux 7.4 内核和 initrd。ESP 中已有副本与 Store 内容一致。GRUB 需另存一份，共 60,357,997 字节（57.56 MiB），不是 24 份。 |
| 恢复 | 未找到第 94 代的独立保护根。现有救援根保护的是另一份闭包，两者共用 ESP 中的内核和 initrd。每周垃圾回收使用 `--delete-older-than 1d`。菜单仍在不代表其引用的系统仍在。 |

## 1. 重新执行只读检查

```sh
bootctl --no-pager status
bootctl --no-pager list --json=short
findmnt -no SOURCE,FSTYPE,FSROOT,OPTIONS -M /boot
findmnt -no SOURCE,FSTYPE,FSROOT -M /
findmnt -no SOURCE,FSTYPE,FSROOT -M /nix
findmnt -no SOURCE,FSTYPE,FSROOT -M /data
lsblk -o NAME,SIZE,PARTTYPE,PARTUUID,FSTYPE,MOUNTPOINTS /dev/nvme0n1
df -B1 /boot
readlink /nix/var/nix/profiles/system
realpath -e /run/booted-system /run/current-system /nix/var/nix/profiles/system
ls -la /nix/var/nix/gcroots /nix/var/nix/gcroots/auto
systemctl --no-pager list-timers nix-gc.timer
```

另用最新的只读固件清单核对完整启动顺序和待生效的覆盖项。将默认入口的 `init=`、内核和每个 initrd 与实际闭包和 ESP 文件比对。只统计有磁盘文件的入口。直接检查根链接及其解析后的目标，仅列出目录不能证明保护有效。Nix 2.35.6 即使在执行 `nix-store -q --roots` 查询时也可能清除失效的自动链接，严格只读核查不要用该命令。

ESP 未挂载或只读、磁盘身份变化、存在意外覆盖项、恢复依赖缺失、正在执行垃圾回收或有其他部署操作时，立即停止。按全部不同的内核和 initrd Store 路径重新计算，包括历史世代、其他 profile 和附加 initrd。此次首次安装要求至少留出向上取整的载荷空间、64 MiB 的 GRUB 文件、FAT 开销及临时文件预算，以及安装后至少 256 MiB 的余量，当前合计 378 MiB。这是本机安全预算，不是安装器保证值。安装后复查实际剩余空间，不能靠删除旧引导文件腾空间。

检查 `/boot/grub`、`/boot/kernels`、`/boot/theme`、`/boot/converted-font.pf2`、`/boot/background.*` 和 `/boot/EFI/NixOS-boot` 是否冲突。首次安装前任一位置已有内容就停止。[原生安装器](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1/nixos/modules/system/boot/loader/grub/install-grub.pl#L666-L675) 会删除 `kernels` 目录中未引用的文件。独立的 EFI 厂商目录不能隔离安装器的全部写入。

## 2. 实机安装的前置条件

1. **确认回退入口。** [现有 EFI 测试](../../tests/grub-efi-guest.sh) 已在 OVMF 中独立注册 GRUB，启动两代系统，单次选择旧引导器并返回 GRUB。它不能证明笔记本固件会显示两个入口，也未验证实机 Linux 7.4 和显卡驱动。安装前确认用户能进入固件启动菜单并识别 Linux Boot Manager。无法使用该路径时停止。
2. **单独授权保护已验证的系统。** 将已验证默认项的系统目录解析为准确的 `/nix/store` 路径。以 root 身份新建直接指向该目录的符号链接，例如 `/nix/var/nix/gcroots/laptop-systemd-boot-recovery`，不得指向世代链接或 `/run` 下的路径。目标名已存在就停止。核实链接原文、最终路径、可执行的 `init` 和所需闭包路径。更新及垃圾回收期间一直保留，直到明确批准退役。不得挪用数据救援根。根不能保留菜单文件或世代编号。
3. **单独授权准备恢复材料。** 记录固件状态、PARTUUID、菜单 ID 和闭包路径。将原有 EFI 引导程序、两个回退引导文件、加载器配置、全部入口及其载荷私密备份到 ESP 之外，包含救援依赖，并验证备份。不得公开密钥、随机种子或机器标识。继续前确认有独立可用的 UEFI 恢复环境，且可以进入旧菜单。同盘备份不能防范整盘故障。
4. **安装前审查构建。** 在另行批准的变更中，只把 [boot.nix](boot.nix) 中的选择器改为 `my.bootloader = "grub";`。构建该版本的笔记本完整系统，不激活。记录基础系统和三个特化的实际路径，按构建产物复核空间预算，检查生成的安装器及 XML。必须使用 `NixOS-boot` 和 `--no-nvram`，不得有 `--removable` 或无关变化，四个目标必须匹配。不预设候选世代编号。

## 3. 仅在获准后试启动

单独授权后，对已审查版本只执行引导构建（在仓库根目录使用 `nixos-rebuild boot --flake .#mooling-laptop`），不切换当前会话。该操作会更新系统 profile 并写入引导文件，运行系统可能仍为旧系统。不要自动重启。若命令失败，即便原生菜单仍在，也按部分更新处理。

核对系统 profile 与审查过的构建一致。按备份核对旧文件、固件启动项及顺序、旧默认项，再检查 ESP 中新生成的 `EFI/NixOS-boot/grubx64.efi`、`grub/grub.cfg`、`grub/grubenv` 和 `kernels`。使用锁定版本的 `grub-script-check` 和 `grub-editenv ... list`。若出现意外 `next_entry`、启动载荷缺失、`init=` 不匹配、原生或历史恢复菜单缺失、剩余空间不足 256 MiB，立即停止。GRUB 安装器不会创建固件入口或 systemd-boot 快捷入口。

**将固件注册与文件安装分开。** 核验通过且用户批准写入 NVRAM 后，再查看 `efibootmgr -v`。按 ESP 的 PARTUUID 和 EFI 路径匹配，不能只看名称。若已有正确且启用的入口就复用，遇到冲突或歧义则停止。仅当入口不存在时，使用重新确认过的磁盘和 ESP 分区号注册一次 GRUB。下例基于本次检查的布局，会将 GRUB 放在首位。这是未来需要特权的写入操作，不是检查命令：

```sh
efibootmgr --create --disk /dev/nvme0n1 --part 1 --label 'NixOS GRUB' --loader '\EFI\NixOS-boot\grubx64.efi'
```

`--create` 通常将新入口插在 `BootOrder` 首位。用 `efibootmgr -v` 复查：只有一个 GRUB 项指向正确的 ESP 和路径，Linux Boot Manager 仍指向 `\EFI\systemd\systemd-bootx64.efi`，所有旧项的相对顺序不变。不预设新编号，不把 `BootCurrent` 当作下次启动项。任何不符都先停止。不要改 `loader.conf`、添加交叉菜单项或替换 `BOOTX64.EFI`。日常 GRUB 重建继续使用 `--no-nvram`，不重复注册。

由用户决定重启。确认固件能看到两个入口。首次进入 GRUB 时明确选择 Noctalia 和 Intel，空白环境块默认启动 NVIDIA。若 GRUB 不显示或启动失败，从固件启动菜单选择 Linux Boot Manager。要持续使用 systemd-boot，就在 BIOS/UEFI 设置中将 Linux Boot Manager 调回第一位并保存。仅从临时菜单选择一次不一定会改变顺序。

## 4. 验收与恢复

- 核对 `BootCurrent` 对应 GRUB 固件入口，并将 `/run/booted-system` 和 `/run/current-system` 与各目标记录的路径逐一对照。四个组合都要检查三个 Btrfs 挂载点、ESP、登录器、合成器显卡、会话及各桌面偏好。验证原生恢复和一个兼容的旧系统。在固件菜单单次选择 Linux Boot Manager，确认进入受保护的 Intel 系统。如果 GRUB 排在首位，验证随后正常启动会回到 GRUB。检查旧救援依赖，不启动救援流程。
- 偏好无法写入时不要依赖 `next_entry` 自动清除。从 Linux Boot Manager 绕过 GRUB，检查 ESP 健康状态及环境块。图形启动失败时选择原 Intel 入口。更改固件顺序不会回滚系统 profile、仓库或用户数据。
- 安装或核对失败时，若 Linux 仍在运行就保留当前会话。将 profile 和 ESP 与保存的状态比对。仅在另行批准后恢复已确认受损的文件。若两个菜单均不可用，用已验证的 UEFI 恢复环境，按记录的标识定位内盘，先只读检查 `@`、`@nix`、ESP 及受保护闭包。不得格式化、重新分区或整盘覆盖 ESP。若依赖缺失，停止并另行审查修复方案。
- 永久回退时，单独审查恢复旧选择器和系统 profile 的步骤。再次进行引导构建前，核实受保护闭包、救援载荷及旧默认项。[systemd-boot 生成器](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1/nixos/modules/system/boot/loader/systemd-boot/systemd-boot-builder.py#L625-L638) 可能清理旧入口和共用载荷。笔记本的 systemd-boot 配置允许写入 EFI 变量，不得将其直接当作不改固件的自动恢复操作。
- 验收后保留两套固件启动项和独立恢复根。更新世代后复查两个加载器、对应路径和 `BootOrder`。如果固件丢失某个入口，先检查文件，再单独决定是否重新注册，不创建重复项或替换回退文件。
