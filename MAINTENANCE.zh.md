# 维护清单

[English](MAINTENANCE.md)

记录仓库中依赖上游修复、外部补丁、临时绕过，或临时替代原始包来源的配置。更新 `flake.lock`、升级相关输入或调整覆盖前，应逐项重新评估；已满足移除条件时，删除覆盖并完成对应验证。

## 审查范围

- 检查 `flake.nix` 的所有输入、`overlays/` 下的全部覆盖（`overrideAttrs`、`fetchpatch`）、不安全包许可，以及被注释禁用的模块或服务。
- 任何 fork 只要用于替代原本由 Nixpkgs、其他 flake 或上游仓库提供的包，就必须在本文档记录；fork 可以属于任意个人或组织，并不限定为本人的仓库。
- 长期维护的独立配置或包源不因其所有者而自动列入；只有存在明确的上游回归、移除或重新启用条件时才需要记录。

## 主机配置例外

### 笔记本引导加载器迁移与 GRUB 组合菜单

- **原因：** [NixOS GRUB 安装器](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1/nixos/modules/system/boot/loader/grub/install-grub.pl#L462-L606) 将当前启动项平铺展示。`modules/system/bootloader/grub/menu.py` 复用标记范围内的 Linux 启动指令来生成桌面快捷入口。上游正式接口支持相同的分组、默认项和各桌面独立偏好后，替换这段适配逻辑。更新 Nixpkgs 时复查启动项格式与安装器参数。
- **恢复：** 按[笔记本试启动与恢复方案](hosts/mooling-laptop/GRUB.zh.md)操作。保持安全启动关闭。仅在获准后单独注册 GRUB，保留 Linux Boot Manager 供固件直接回退。直接检查 ESP 中的实际入口和垃圾回收根链接解析后的目标。查询根时 Nix 可能清除失效的自动链接。切换前用独立的垃圾回收根保留一份已验证可启动的旧菜单目标。即使 EFI 文件仍在，每周清理旧世代也可能使旧菜单失效。不得删除另一套加载器或覆盖其回退路径。
- **失败处理：** 原生安装器先写入菜单，再运行适配脚本。当前目标缺失、重复、多出未声明目标、标记不明确或语法错误时，脚本必须报错并保留本次生成的原生菜单。这不等于恢复上次的安装结果。更新失败后先检查原因，再考虑重启。
- **偏好无法写入：** 环境块已满或磁盘只读时，新选择可能无法保存，但仍可继续启动。环境块损坏时回退到首个可用选项。[NixOS 使用 `save_env` 清除 `next_entry`](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1/nixos/modules/system/boot/loader/grub/install-grub.pl#L312-L327)。介质只读时，同一个单次请求可能重复执行，直到某次启动恢复可写并清除请求。GRUB 报告写入错误后，不要依赖单次启动自动返回。手动选择已知可用的入口，检查 EFI 分区和 `grubenv` 后再尝试。
- **验证：** 运行 `nix eval --offline --impure --json --file tests/boot-profiles-eval.nix` 检查四种 GRUB 配置，运行 `nix eval --offline --impure --json --file tests/systemd-boot-eval.nix` 检查笔记本回退配置和平板配置。缓存 GRUB 后，运行 `nix build --offline --no-link --impure --file tests/grub-menu.nix`，使用锁定版本的 `grub-script-check` 检查临时菜单并验证异常处理。
- **原生菜单测试：** 缓存安装器依赖后运行 `nix build --offline --no-link --impure -L --file tests/grub-native.nix`。[上游图形设置代码](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1/nixos/modules/system/boot/loader/grub/install-grub.pl#L337-L435) 可能在 `extraConfig` 首行前留下缩进。独占一行的标记前允许空格和制表符，仍要求标记恰好一对且顺序正确。原生菜单生成器变化时复查。在构建沙箱内，测试重定向挂载信息、世代链接和引导路径，仅记录 EFI 安装参数，不安装 GRUB，并对原生输出运行组合菜单钩子。
- **偏好测试：** 缓存 QEMU、OVMF 和 FAT 工具后，运行 `nix build --offline --no-link --impure -L --file tests/grub-preferences.nix`。多次独立的 EFI 启动共享临时 FAT32 镜像。除模拟菜单外，测试还使用四代原生菜单，包括上游单次启动逻辑和历史入口。测试以串口替代图形显示，检查标记文件而不加载 Linux。
- **完整 EFI 测试：** 在启用沙箱、支持 KVM 且已缓存依赖的 x86_64 Linux 构建机上运行 `nix build --offline --no-link --impure -L --file tests/grub-efi.nix`。已有缓存时添加 `--rebuild` 可重新执行。只运行 Nix 构建，不在宿主机直接执行来宾脚本。制盘虚拟机创建一次性 6 GiB GPT 磁盘，其中包含 512 MiB FAT32 EFI 分区、Btrfs 子卷 `@` 和 `@nix`，以及可启动的 systemd-boot 入口。后续启动仅使用该磁盘和独立的 OVMF 变量存储，不连接网络、不共享宿主目录，也不从外部指定内核。
- **验收范围：** 两次运行原生 GRUB 安装器都必须保留原有引导文件和固件启动项。仅测试程序在来宾固件中单独注册 GRUB。来宾检查两代系统的实际挂载、已启动系统及内核参数，并验证第二代四种组合、单次请求、原生恢复、历史世代、回到原 systemd-boot 入口以及随后正常启动 GRUB。测试使用笔记本的启动清单和最小化 NixOS 系统，不运行真实桌面会话或显卡驱动。测试通过不代表实机硬件兼容，也不能保护实机恢复所需的系统闭包免遭垃圾回收。

### 平板内核、固件和输入设备

- **来源：** 在上游内核支持本机前，使用 [nabu 硬件模块和 CI 内核包](https://github.com/Mooling0602/nixos-hardware-xiaomi-nabu/tree/85895e80bf1bfc1ed6892cf2cff8605a98999e9c) 提供 `7.4.0-krjy`。UFS、面板和背光驱动已内建，不叠加 6.17 补丁。按名称而非序号匹配 PMIC RTC。替代固件和工具通过[真机验收](https://github.com/Mooling0602/nixos-hardware-xiaomi-nabu/blob/85895e80bf1bfc1ed6892cf2cff8605a98999e9c/TESTING.zh.md)前，保留 [nabu-system](https://github.com/Mooling0602/nabu-nixos-wm/tree/f1e7199f9faad625d4ffa7af666b149f6154d621)。协处理器和 Wi-Fi 关机服务各保留一套。平板禁用仅支持 x86 的 thermald。
- **Iris 视频：** 图形配置允许在打开设备时启动固件，并启用[可缓存的 CAPTURE MMAP 缓冲区](https://github.com/Kumar-Jy/linux/commit/0a25d34e33aefe3652b10d8a5d47ea8bde0712e3)，供 CPU 读取硬件输出。此前通过的 H.264 短时硬解和硬编测试均未开启缓存，硬编已测至 2560×1600、每秒 60 帧。缓存开启后的表现和持续录屏稳定性仍需分别进行[真机验证](https://github.com/Mooling0602/nixos-hardware-xiaomi-nabu/blob/85895e80bf1bfc1ed6892cf2cff8605a98999e9c/VIDEO.zh.md)。用以下命令校验合并后的 Venus 镜像，不启动固件。摘要变化时应核实固件来源。摘要一致不代表兼容。

  ```sh
  drv=$(nix eval --no-update-lock-file --raw \
    '.?dir=platforms/aarch64-linux#nixosConfigurations.mooling-mipad5.config.system.checks' \
    --apply 'xs: (builtins.head (builtins.filter (x: x.name == "nabu-check-venus") xs)).drvPath') &&
    nix build --no-link --print-out-paths "$drv^*"
  ```

- **Iris 访问限制：** 设备探测就可能导致系统挂死。[主机规则](hosts/mooling-mipad5/iris.nix)让 `qcom-iris-*` 跳过 [V4L 识别](https://github.com/systemd/systemd/blob/v262.2/rules.d/60-persistent-v4l.rules)和[当前登录用户的自动授权](https://github.com/systemd/systemd/blob/v262.2/rules.d/70-uaccess.rules)，将这些节点设为 `root:root`、权限 `0600`，并关闭 WirePlumber 主配置的视频采集探测。这不能阻止特权进程探测。确认自动探测和普通用户访问安全后再解除限制。驱动、systemd 或 WirePlumber 变化后，运行 `nix eval --impure --json --file tests/platforms-eval.nix`，并构建平板系统以检查合并后的规则。
- **启动核验：** 图形登录后检查 `cat /sys/module/qcom_iris/parameters/{allow_fw_boot,cached_capture}` 两项均输出 `Y`。按 sysfs 名称定位两个 Iris 节点，以桌面用户身份确认均无读写权限，查看 `journalctl -b -k -g 'iris|venus|video-codec'`，不要打开节点。若开启缓存导致异常，在 [hardware.nix](hosts/mooling-mipad5/hardware.nix) 中关闭 `cachedCapture`。若要关闭 `allowFirmwareBoot`，也必须关闭 `cachedCapture`。配置变化时同步更新[平台测试](tests/platforms-eval.nix)。
- **RTC 和电量计：** [7.4 的 SDAM 驱动](https://github.com/Kumar-Jy/linux/blob/429a668ef3e9f93d0f482ddc62ffb33f5b238635/drivers/nvmem/qcom-spmi-sdam.c#L165-L172)已将寄存器前缀和 PBS 触发寄存器计入 NVMEM 地址范围，不要重复应用 7.3 的补丁。启动后执行 `timedatectl status` 和 `journalctl -b -k -g 'rtc-pm8xxx|qcom-fg'`，确认 PMIC RTC 注册成功且两个驱动均未报 `-34`。仅网络校时成功不能证明 RTC 正常。
- **音频：** [板级 UCM 配置](https://github.com/Mooling0602/nixos-hardware-xiaomi-nabu/blob/8f60f8e1490eedaf0faf864c17d51d0e37dd43fd/ucm.nix)负责双向 `HiFi` 和仅播放的 `HiFi-Playback`，不再使用主机混音脚本或重复的音量规则。冷启动后，用 `wpctl status` 确认真正的扬声器和麦克风已被选为默认设备。检查播放路由、四个功放的 4 ms 渐变和实际模拟增益。UCM 不设置增益，不要为补偿音量而调高增益。按上文的真机验收说明核实功放保护和校准。播放异常时退回已验证的系统配置。
- **音量与停录：** [板级音量规则](https://github.com/Mooling0602/nixos-hardware-xiaomi-nabu/blob/8f60f8e1490eedaf0faf864c17d51d0e37dd43fd/modules/audio.nix)仅为内置声卡设置初始值，已保存的音量优先。用 `wpctl get-volume @DEFAULT_AUDIO_SINK@` 和 `wpctl get-volume @DEFAULT_AUDIO_SOURCE@` 检查实际音量。经许可试播前确认输出低于 30%。经许可录音后，对照空闲基线检查 `TX5 HPF cut off` 和 `TX6 HPF cut off`，并检查 `journalctl -b -k -g 'underflow error on TX port 5'`。不要写死截止频率。停止 WirePlumber 前先切换到 `off`。
- **Wi-Fi：** 首版 `7.3.11-krjy` 缺少 `CONFIG_CRYPTO_MD5`，导致 iwd 报 `No HMAC(MD5) support found` 后退出。启动新系统代后，在已知热点附近依次执行 `zgrep '^CONFIG_CRYPTO_MD5=y$' /proc/config.gz`、`systemctl is-active iwd` 和 `nmcli device wifi list --rescan yes`。
- **首次构建：** 若缓存设置尚未生效，请附加以下两项缓存选项。如果计划编译 CI 内核本身，请停下检查。为 ASLR 生成内核配置、整理模块是独立步骤。

  ```sh
  nix build --dry-run --no-link --no-update-lock-file \
    --option extra-substituters https://xiaomi-nabu.cachix.org \
    --option extra-trusted-public-keys 'xiaomi-nabu.cachix.org-1:66LXnj7giR9gWfY0T6RXw2ijLx9ebTMsPdxvdD9A5cQ=' \
    '.?dir=platforms/aarch64-linux#nixosConfigurations.mooling-mipad5.config.system.build.toplevel'
  ```

- **启动前：** 保留可用的 7.3.11 和 6.17 系统代、对应 EFI 文件和独立恢复途径。在更改系统 profile 前，防止每周自动清理删除回退代。用 `df -B1 /boot/efi` 对照新 Image、initrd 和单个配套 DTB 的实际大小，不用缓存压缩大小估算。确认开盖唤醒、热重启 Wi-Fi、RTC、充电电流、电池温度和扬声器控制正常后再依赖新内核。
- **触摸板：** Nixpkgs 尚未提供 [TouchpadEmulator](https://gitlab.com/CalcProgrammer1/TouchpadEmulator)。`apps/touchpad-emulator/` 打包提交 `aa6a4871`，针对面板的 270 度旋转使用 `--rotation-override 90` 启动。Nixpkgs 收录后替换本地包，不再需要该功能时移除可选导入。
- **验证：** 在平板上运行 `test -w /dev/uinput`，启动 TouchpadEmulator，检查点按、滚动、指针方向和音量键。旋转参数仅在 Niri 下验证过，仍需在 Umbriel 下复查。

### 笔记本 Noctalia 锁屏使用 Howdy

- **位置：** `hosts/mooling-laptop/desktop/noctalia/howdy.nix`，由笔记本的 Noctalia 桌面入口导入。
- **原因：** greetd 的 PAM 认证经 `login` 传入口令以解锁 oo7 keyring，人脸认证不能提供口令。Noctalia 5.8.0 的锁屏默认也使用 `login`，因此不能直接在那里启用 Howdy。上游从 5.6.0 起支持在构建时选择独立 PAM 服务，并允许用 `NOCTALIA_PAM_HELPER_PATH` 指定同版本 helper，见 [打包说明](https://github.com/noctalia-dev/noctalia/blob/v5.8.0/PACKAGING.md) 与 [5.8.0 FAQ](https://docs.noctalia.dev/noctalia/v5.8.0/getting-started/faq/)。
- **实现：** 声明 `noctalia-lock` PAM 服务，依次使用 `sufficient` 的 Howdy、`sufficient` 的系统密码以及拒绝规则，认证阶段不启用 `nullok`。仅编译当前 Noctalia 包的同一份源码里的 PAM helper，将服务名设为 `noctalia-lock`，并仅向 Noctalia 用户服务设置 helper 路径；Shell 本体仍使用 nixpkgs 缓存。原有 `login`、`greetd` 与 oo7 配置不变。`allow_empty_password = true` 已在共享配置声明，锁屏空回车才开始识别；不支持自动扫描，识别失败后可输入密码再次提交。运行时 `settings.toml` 优先级更高，若覆盖了该选项需自行调整。
- **边界：** 人脸认证不能提供 keyring 口令；正常登录时仍须输入密码。锁屏人脸解锁只恢复当前会话，不保证解锁用户后来手动锁定的 keyring。两个认证方法均需在目标机器上实测，构建通过不能证明摄像头、识别或真实密码回退正常。helper 只构建上游的单个目标，不运行需要完整 Shell 构建的测试；Shell 与 helper 使用协议版本校验。
- **移除条件：** 不再需要锁屏人脸识别，或 Noctalia 提供无需单独编译 helper 的独立服务配置时，重新评估该模块。恢复默认前确认 `login` 上的 Howdy 仍关闭，并验证密码锁屏和登录时 keyring 解锁。
- **复查命令：** `systemctl --user cat noctalia.service` 应包含 `NOCTALIA_PAM_HELPER_PATH`；`cat /etc/pam.d/noctalia-lock` 应先列 Howdy，再列 `pam_unix`；`cat /etc/pam.d/login /etc/pam.d/greetd` 应保留 oo7 登录链且不启用 Howdy。重建并重新加载用户服务后，分别实测空回车人脸识别、遮住摄像头后的密码回退，以及重新登录后 keyring 解锁；若锁屏无法解锁，使用保留的 `tty2` 逃生通道。

### 笔记本的 Steam 数据存放在 @data 子卷

- **位置：** `hosts/mooling-laptop/steam-storage.nix`。Steam 主目录位于 `/data/Games/SteamClient`，`~/.steam` 与 Millennium 配置和插件目录位于 `/data/Games/SteamState`，Home Manager 在原位置维护兼容链接。
- **原因与处理：** `/data` 与 `/` 共用 Btrfs UUID。Steam 启动包装器和 Home Manager 都要求 `/data` 是独立挂载点，且 UUID 与配置一致，文件系统根路径为 `/@data`，以免 Steam 在错误的子卷中重建目录。启动包装器还会检查四个链接，Home Manager 在接管链接前检查目标和现有路径。包装器保留 Steam 的 `override` 与 `steam-run` 接口，继续使用 `steamWithMillennium`。游戏自行写入的其他用户目录和 Nix store 中的软件闭包不受此迁移管理。
- **迁移前副本：** `/data/Games/SteamMigrationBackup-20261218` 保存原有四个目录，迁移时已做逐文件校验。此副本不随配置自动删除，可在确认客户端、主题、插件及游戏数据后自行处理。
- **移除条件：** 不再需要把 Steam 数据放在 `/data` 下时，先退出 Steam 并备份数据，恢复四个原路径，再移除主机模块和导入。若改用其他子卷，需同步调整挂载定义和保护检查。
- **复查命令：** `findmnt -rn -o UUID,FSROOT --mountpoint /data` 应显示根文件系统 UUID 和 `/@data`。检查 `readlink -f ~/.local/share/Steam ~/.steam ~/.config/millennium ~/.local/share/millennium`；重建后启动 Steam，检查 `~/.local/share/Steam/logs/console-linux.txt` 中 Millennium 的启动记录，确认主题、插件与实际游戏。Steam 官方游戏库迁移说明见 [Steam Support](https://help.steampowered.com/en/faqs/view/4BD4-4528-6B2E-8327)。

## 上游包源替换

### OpenCode 命令行版和桌面版

- **位置：** `overlays/custom-packages.nix` 从 [Numtide 的 llm-agents](https://github.com/numtide/llm-agents.nix) 获取两个包，使其存储路径与 `cache.numtide.com` 发布的二进制包一致。
- **原因：** 排查 2.6.7 时，官方缓存缺少这两个 Nixpkgs 构建产物。Numtide 虽然缓存了两个包，但即使版本相同，也不能直接替代 Nixpkgs 的构建产物。
- **移除条件：** 锁定的 Nixpkgs 能稳定命中两个包的缓存后，移除这两项 OpenCode 覆盖。Pi 继续使用 `llm-agents`。
- **验证：** 在本地没有这两个构建产物的机器上，用 Bash 运行 `nix build --dry-run .#nixosConfigurations.mooling-laptop.pkgs.{opencode,opencode-desktop}`，确认两个包都不需要本地构建。

### Clash Nyanpasu 客户端和特权服务

- **位置：** `apps/clash-nyanpasu/default.nix` 将图形主机的 `programs.clash-nyanpasu.package` 设为 [clash-nyanpasu-nightly](https://github.com/Mooling0602/nix-packages/tree/e1731b67e62fa22f508636473164d4f66b859b3a/pkgs/by-name/cl/clash-nyanpasu-nightly)。删除该包覆盖即可恢复模块默认的稳定版。
- **原因：** [缓存工作流](https://github.com/Mooling0602/nix-packages/actions/runs/52905532121)将包含 `nyanpasu-cli` 的夜间版客户端和配套服务发布到 `mooling.cachix.org`。特权服务能执行用户提供的内核，因此只允许主机所有者控制。通过 [Nixpkgs PR #595008](https://github.com/NixOS/nixpkgs/pull/595008) 跟踪原生集成进展。
- **ARM 缓存：** 平板使用 `nix-packages` 和系统 Nixpkgs `c4761e97a7a1`，与 [ARM 缓存任务](https://github.com/Mooling0602/nix-packages/actions/runs/52905532121/job/163790346007)的客户端及服务输出均匹配。用 `nix path-info --store https://mooling.cachix.org --sigs "$(nix eval --raw '.?dir=platforms/aarch64-linux#nixosConfigurations.mooling-mipad5.config.programs.clash-nyanpasu.package.outPath')"` 核对平板客户端，并检查上文的平板构建计划。
- **路由：** 为 TUN 保留宽松的反向路径检查。笔记本的 `mihomo-bypass.nix` 用优先级 8997 和 8998 让局域网和 SSDP 流量走主路由表。VMware 用优先级 8994 防止 DDNS 发布 TUN 的 IPv6 地址。两项旁路都依赖特权服务启用。平板没有旁路规则。
- **移除条件：** Nixpkgs 的客户端和服务支持相同的用户绑定和 TUN 工作流程后，改用 Nixpkgs。分别验证 Mihomo 自动路由下取消旁路后 UPnP 发现或公网 IPv6 检测仍正常，再移除对应规则。
- **验证：** 更新输入后，用 `nix path-info --store https://mooling.cachix.org --sigs "$(nix eval --raw .#nixosConfigurations.mooling-laptop.config.programs.clash-nyanpasu.package.outPath)"` 核对实际输出路径的缓存签名。在 Bash 中运行 `nix build --no-link .#nixosConfigurations.{mooling-laptop,vmware}.config.system.build.toplevel`。激活后检查 `systemctl status elaina-nyanpasu-service` 和 `id -nG`。开启 TUN 后，在笔记本检查 `ip rule`，在 VMware 检查 `ip -6 rule`。

### 笔记本的 Niri 开发版：验证 NVIDIA 渲染时的背景模糊

- **位置：** `hosts/mooling-laptop/desktop/noctalia/niri/package.nix`。只要笔记本 Noctalia 会话列表中有 Niri，即使默认是 Umbriel，也会将 Nixpkgs 的 Niri 26.04 源码替换为上游 2026-10-31 的固定提交。DMS 仍用未修改的 Nixpkgs 版 Niri。Noctalia 主机的 `niri/host.kdl` 根据所选的合成器 GPU 选择渲染设备。
- **原因：** 内屏由 Intel 驱动而 Niri 在 NVIDIA 上渲染时，26.04 的非 xray 模糊不可见。上游 [niri#4378](https://github.com/niri-wm/niri/issues/4378) 描述了相同拓扑，并在更新 Smithay 后关闭。第 92 代中用户确认开发版模糊可见，渲染日志确认使用 NVIDIA。此次验证仅覆盖 Noctalia，不代表 DMS 的软件包。NVIDIA 同时运行 Niri、OBS 和 NVENC 时，1440p60 的短录帧率正常。
- **注销观察：** 第 92 代中，Umbriel 在 NVIDIA 模式下两次退出时崩溃于 `wlr_texture_destroy`，在 Intel 模式下正常退出。仅 NVIDIA 启用了 CPU Copy，但尚不能据此认定因果关系。Niri 注销时 GNOME 门户失去 Wayland 连接后以状态 1 退出，输入门户记录管道断开。两者均未阻止再次登录。升级后用 `journalctl --user -b -u umbriel -u niri -u xdg-desktop-portal-gnome -u niri-input-portal` 复查，不屏蔽失败记录。
- **取舍：** 需要本地编译未发布的 Niri，可能引入其他回归；验证前保留旧系统 generation。客户端可以正常登录后，再核对模糊、OBS 录屏、屏幕共享及日常会话。
- **移除条件：** 锁定 nixpkgs 的正式 Niri 已包含相关 Smithay 修复，并在本机同时验证模糊和录屏正常时，删除包覆盖及导入。若开发版仍不正常或引发回归，可先启动普通的 Intel 渲染启动项或旧世代，再排查问题。
- **复查命令：** 从 `noctalia-nvidia` 特化启动。`systemctl --user status niri` 中运行路径应含 `26.04-unstable-2026-10-31`；上游源码内的版本字符串仍为 `26.04`，所以 `niri --version` 不能区分这两个构建。用 `journalctl --user -u niri -b | grep 'using as the render node'` 确认 NVIDIA，用 `niri validate -c ~/.config/niri/config.kdl` 检查配置；运行 `nvidia-offload obs`，用屏幕采集与 NVENC 实测 1440p60，查看渲染及编码丢帧并确认画面。上游状态见 [niri#4378](https://github.com/niri-wm/niri/issues/4378) 和 [niri#4395](https://github.com/niri-wm/niri/pull/4395)。

### 已移除：笔记本 DMS Niri GPU 配置包装

- **替代方案：** `hosts/mooling-laptop/desktop/dms/default.nix` 通过 `programs.niri.settings.debug.render-drm-device` 声明 Niri 的[渲染设备](https://niri-wm.github.io/niri/Configuration:-Debug-Options.html)。主机已为每个启动变体提供 `laptopCompositorRenderDevice`。Home Manager 将设备写入 `hm.kdl`，Niri 使用标准入口，无需临时文件或服务覆盖。`dms/*.kdl` 继续由 DMS 管理。
- **复查方法：** 运行 `nix build --offline --no-link --impure --file tests/dms-niri.nix`，验证两个变体在有无动态片段时的配置。分别登录后，检查 `niri validate -c ~/.config/niri/config.kdl` 和 `journalctl --user -u niri -b | grep 'using as the render node'`。配置语法检查不能确认实际使用的显卡。两个变体均通过实机登录验证前，保留已知可用的世代。

### DMS 生成 `input.kdl` 却未将其加入 Niri include

- **位置：** `modules/desktop/dms/compositor/niri/home.nix` 的 `programs.dank-material-shell.niri.includes.filesToInclude`。
- **原因：** DMS 2.3 在 `quickshell/Services/NiriService.qml` 的 `generateNiriInputConfig` 中把键盘、触摸板、鼠标与触摸设置写入 `~/.config/niri/dms/input.kdl`，但其 Niri Home Manager 模块的默认 include 列表只有 `alttab`、`animations`、`binds`、`colors`、`cursor`、`layout`、`outputs`、`windowrules` 与 `wpblur`。缺少 `input.kdl` 的 include 时，这些输入设置不会生效。
- **当前处理：** 在 DMS 的 Niri Home Manager 模块中显式声明完整 include 列表并加入 `input`。生成的 `~/.config/niri/config.kdl` 以 `optional=true` 包含 `dms/input.kdl`，因此首次启动时片段尚不存在也不会让 Niri 配置失效。
- **上游：** [DMS 2.3 `distro/nix/niri.nix`](https://github.com/AvengeMedia/DankMaterialShell/blob/a798854751d6d6bafed08d9170773e8cabfdb220/distro/nix/niri.nix) 与 [`quickshell/Services/NiriService.qml`](https://github.com/AvengeMedia/DankMaterialShell/blob/a798854751d6d6bafed08d9170773e8cabfdb220/quickshell/Services/NiriService.qml)。
- **移除条件：** 当 DMS 的默认 `filesToInclude` 包含 `input` 后，可移除显式列表覆盖。每次更新 DMS input 时都要重新核对列表。
- **验证：** `nix eval --offline --impure --json --expr 'import ./tests/dms-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'` 检查生成的 include 列表。运行时 `grep -F 'dms/input.kdl' ~/.config/niri/config.kdl` 与 `niri validate -c ~/.config/niri/config.kdl` 应通过，DMS 中修改键盘或触摸板设置后应写入 `~/.config/niri/dms/input.kdl`。

### `niri-input-portal` 提供 niri 缺失的 InputCapture 门户后端

- **位置：** `overlays/custom-packages.nix` 的 `nix-packages` 条目；`modules/desktop/dms/xdg-portals.nix` 与 `modules/desktop/noctalia/compositor/niri/xdg-portals.nix` 的 `xdg.portal.extraPortals`、`xdg.portal.config` 与 `systemd.user.services`（两个桌面层各留一份同内容配置，因为门户跟随桌面层加载）；`Mod+Shift+Space` 逃生键位于 `modules/desktop/noctalia/compositor/niri/niri-config.kdl` 与 `modules/desktop/dms/compositor/niri/home.nix` 的 `programs.niri.settings.binds`。包本体与本地补丁 `fix-eis-device-region.patch` 位于 `Mooling0602/nix-packages` 的 `pkgs/by-name/ni/niri-input-portal/`。
- **影响：** niri 未实现 `org.freedesktop.impl.portal.InputCapture`，而 `xdg-desktop-portal-gnome` 只在 niri 提供 `org.gnome.Mutter.InputCapture` 时才发布该接口，因此 Deskflow、Synergy 3、Input Leap 等在 niri 下作为 server 共享键鼠时会以 `failed to initialize input capture session` 失败。nixpkgs 未收录该后端，故自行打包并跟踪上游 `main`（上游无 tag 与 release）。
- **当前处理：** `InputCapture` 与 `Clipboard` 必须一起指向 `niri-input`，否则客户端可能反复创建和销毁会话。DMS 在 `common` 和 `niri` 中声明，Noctalia 仅在 `niri` 中声明。Home Manager 的 D-Bus 单元去掉上游可能静默跳过激活的 `ConditionEnvironment=WAYLAND_DISPLAY`，Noctalia 改为检查 `XDG_CURRENT_DESKTOP=niri` 和 `Requisite=niri.service`。两个桌面都把 `Mod+Shift+Space allow-inhibiting=false` 绑定到 `niri-input-portal --release`，让合成器先于客户端处理按键以退出捕获。
- **本地补丁：** `fix-eis-device-region.patch` 让后端下发 `ei_device.region`。上游从不下发，而这是 libei 客户端唯一能确定"本机屏幕"尺寸的信息：缺失时 Deskflow 保持 1×1 的屏幕模型，每次捕获激活的光标位置都被压到 `(0, 0)`，该点先满足上边缘判定，于是下边缘与右边缘成为死代码：客户端配在本机下方或右侧时指针切不过去，配在上方反而能用。补丁在 `ConnectToEIS` 时取一次输出布局并集，在创建每个 device 的回调里、`ei_device.done` 之前下发；顺序是硬要求，libei 只在构建 device 时读取 region，协议中没有 region 事件，晚发等同于没发。
- **上游：** [Qingswe/niri-input-portal](https://github.com/Qingswe/niri-input-portal)；缺口跟踪：niri [#823](https://github.com/YaLTeR/niri/issues/823)（自 2024-11 起 open）、[#1966](https://github.com/YaLTeR/niri/pull/1966)（未合并）。region 必须在 `ei_device.done` 之前下发的旁证是 mutter 的 `483601844b4c72fc34b1818a59fef7879cdb5238`（"backends/eis-client: Do not add device before adding EIS regions"）。
- **移除条件：** 上游自行下发 `ei_device.region` 后删除 `fix-eis-device-region.patch` 及其 `patches` 条目。Nixpkgs 收录可用后端后移除 overlay。Niri 原生支持 InputCapture 后再移除后端、成对的路由和服务。Umbriel 已将 InputCapture 路由到原生 v2 后端，并禁用 Clipboard。
- **复查方法：** 重建并重启 `xdg-desktop-portal` 后读取门户能力值，接入后应为 `u 3`（keyboard | pointer），未接入时为 `u 0`：

  ```fish
  busctl --user get-property org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.InputCapture SupportedCapabilities
  ```

  补丁是否仍然必要，直接看上游有没有自己调用 `.region(` 即可，无需构建：

  ```fish
  curl -s https://raw.githubusercontent.com/Qingswe/niri-input-portal/main/src/eis_server.rs | grep -n '\.region('
  ```

  补丁生效的现场证据：以 `NIRI_INPUT_PORTAL_LOG=debug` 启动后端，客户端连接时应出现 `reported device region <宽>x<高>`（pointer 与 keyboard 各一条），客户端侧 Deskflow 日志则由 `logical output size: unchanged (no region-reporting device present)` 变为 `logical output size: <宽>x<高>@0.0`，`active sides` 由 `T (0x08)` 变为 `B (0x10)`。

## 临时构建绕过

### KRecorder 导出录音时引用了不存在的对话框属性

- **位置：** `apps/krecorder.nix` 中的 `kdePackages.krecorder` 覆盖。
- **原因：** 26.08.2 的 `RecordingListPage.qml` 使用 Qt 6 `FileDialog` 中不存在的 `fileUrl`，选择导出路径后报 `ReferenceError`，无法复制录音。补丁改用 Qt 6 的 `selectedFile`，保留原来的路径解码和复制逻辑。
- **上游：** [KRecorder 源码](https://invent.kde.org/multimedia/krecorder)；[Qt FileDialog 文档](https://doc.qt.io/qt-6/qml-qtquick-dialogs-filedialog.html#selectedFile-prop)。
- **移除条件：** 上游版本修复该引用后删除覆盖；`--replace-fail` 会在旧代码消失时令构建失败，提醒重新检查。
- **复查方法：** 重建后在 KRecorder 中对一段录音选择「导出到位置」，使用含空格或中文的文件名，确认目标文件存在且可播放。

### Ely Office 的 AppImage 运行环境缺少 libgpg-error

- **位置：** `apps/ely-office/default.nix` 中的 `elyOffice`、`fixedElyPkgs` 与 `fixedElyNixpkgs`。
- **影响：** 上游 flake 的 0.1.13 运行环境只额外提供 Vulkan、Wayland 和 libxkbcommon。ElyDoc、ElyTable、ElyShow、ElyPDF 与 ElyMail 启动时报 `libgpg-error.so.0: cannot open shared object file`，即使构建和系统切换成功也无法启动。
- **当前处理：** 用跟随本仓库 nixpkgs 的上游 flake 重新计算原始输出，仅给 `appimageTools.wrapType2` 的 `extraPkgs` 追加 `libgpg-error`。继续使用上游的 AppImage 地址、哈希、桌面入口和其他依赖。七个应用均已实际启动并创建窗口；尚未覆盖各应用的功能测试。
- **上游：** [ElyOffice](https://github.com/ELY-Open-Source/ElyOffice) 的 `flake.nix`；锁定版本见 `flake.lock`。
- **移除条件：** 更新上游输入后，未加本地覆盖的套件在本机七个应用均能正常创建窗口。届时直接使用 `ely-office.packages.${system}.default`，并删除本条记录。
- **复查方法：** 构建不带覆盖的上游套件，逐个启动输出目录的 `bin/ely-doc`、`ely-table`、`ely-show`、`ely-pdf`、`ely-mail`、`ely-tree` 与 `ely-mark`，确认窗口出现且日志没有缺库错误：

  ```sh
  nix build --impure --no-link --print-out-paths --expr '(builtins.getFlake (toString ./.)).inputs.ely-office.packages.x86_64-linux.default'
  ```

### `dlib` 的 `build-cores.patch` 失配（Python 3.14 / dlib 20.0.1）

- **位置：** `overlays/python-fixes.nix` 的 `pythonPackagesExtensions` 覆盖 + `patches/dlib-build-cores.patch`。
- **影响：** nixpkgs 输入更新后 dlib 升级到 20.0.1，`python3.14-dlib` 构建失败，连带依赖它的 `face-recognition`、`howdy`、`pam.d` 及整个 `nixos-system-*` 闭包全部失败。两处独立的 20.0.1 上游回归：
  1. `setup.py` 把 `num_available_cpu_cores()` 从 `class CMakeBuild` 内部移到模块顶层，nixpkgs 自带 `build-cores.patch`（按旧行号 `-170,23` 书写）在 `patchPhase` 报 `Hunk #1 FAILED`。
  2. `CMakeBuild` 不再把 `--set` 注册为 distutils 的 `user_options`，而 `get_extra_cmake_options()` 只在 `build_extension` 运行时（distutils 已解析完命令行之后）才手工清理 `sys.argv`；因此 nixpkgs 默认 `preConfigure` 通过 `--set` 传递 CMake flags 时会报 `error: option --set not recognized`。
- **当前处理：** 用 `./patches/dlib-build-cores.patch`（针对 dlib 20.0.1 新源码，函数体替换为 `return os.getenv("NIX_BUILD_CORES", 1)`，语义与上游一致）替换 `dlib` 的 `patches`；并覆盖 `preConfigure`，把 nixpkgs `cmakeFlags` 中本就以 `DLIB_` 开头的项（如 `-DDLIB_USE_CUDA:BOOL=FALSE`，先剥离 `:TYPE` 类型后缀，因环境变量名不能含 `:`）导出为同名环境变量（dlib 20.0.1 从 `DLIB_*` 环境变量读取选项并原样作为 CMake 变量名），不再生成 `--set`；`BUILD_SHARED_LIBS`、`USE_SSE/AVX` 等非 `DLIB_` 前缀项由 dlib 默认决定。
- **上游：** NixOS/nixpkgs issue https://github.com/NixOS/nixpkgs/issues/424045 ；dlib 源码 https://github.com/davisking/dlib
- **移除条件：** Nixpkgs 自带的 `build-cores.patch` 在 dlib 20.0.1（或更新）的 `setup.py` 上可干净应用，或上游已对补丁做出对应适配。
- **复查方法：** 更新 nixpkgs 后，临时移除该覆盖并运行：

  ```fish
  nix build .#nixosConfigurations.mooling-laptop.config.system.build.toplevel --no-link
  ```

  构建成功后删除覆盖（连同 `patches/dlib-build-cores.patch`），再重复同一命令确认。

### `click-threading` 的 Python 3.14 测试收集失败

- **位置：** `overlays/python-fixes.nix` 的 `pythonPackagesExtensions` 覆盖。
- **影响：** `click-threading 0.5.0` 的 pytest 会将 `docs/conf.py` 作为 doctest 模块收集；该文件导入 Python 3.14 已移除的 `pkg_resources`，导致构建失败，并阻断依赖它的 `vdirsyncer`、`khal` 及 Home Manager 系统闭包。
- **当前处理：** 只将 `docs/conf.py` 加入 `disabledTestPaths`，其余测试与 `pythonImportsCheck` 仍会执行。
- **相关提交：** `30fa899`（`fix: disable pytest of module "docs/conf.py" for python package click-threading`）。
- **上游：** https://github.com/click-contrib/click-threading/ ，Nixpkgs 包定义： https://github.com/NixOS/nixpkgs/blob/nixos-unstable/pkgs/development/python-modules/click-threading/default.nix
- **移除条件：** Nixpkgs 为该包原生跳过该文档配置、上游移除 `pkg_resources` 依赖，或升级后的包在不使用本覆盖时可成功构建。
- **复查方法：** 临时移除此覆盖后运行：

  ```fish
  nix build .#nixosConfigurations.mooling-laptop.config.system.build.toplevel --no-link
  ```

  成功后删除覆盖，再重复同一命令确认。

### `ltrace` 的 `demangle` 测试在 GCC 16 下编译失败

- **位置：** `apps/ltrace.nix` 的 `ltrace` 覆盖。
- **影响：** nixpkgs 输入更新到 `nixos-26.11pre1082427.b4fd65b198c5` 后，工具链默认编译器升到 GCC 16.2.0。`testsuite/ltrace.minor/demangle-lib.cpp` 里的 `volatile int Fv_Vi(void)` 触发 GCC 16 新增的 `-Wvolatile` 警告，而 ltrace 的测试框架（`testsuite/lib/ltrace.exp` 中 `if { $result != "" ... }`）只判断编译器输出是否为空：任何输出（含 warning）都算 "compile failed"。测试程序因此未生成，`make check` 报 15 个 unexpected failures 并以退出码 2 结束。
- **附带影响：** 上游 Hydra 构建同一派生（`049gzs92…` → 输出 `0l6dxxqz…-ltrace-0.7.91`）同样失败（[build 347357345](https://hydra.nixos.org/build/347357345)，`buildstatus` 为 failed），该输出因此没有任何二进制缓存；本机重建时必然回落为本地构建并复现同一失败。
- **当前处理：** 按上游 MR !112 的思路，在 `postPatch` 中删除 `demangle-lib.cpp` 与 `demangle.cpp` 里 `Fv_Vi` 的 `volatile` 限定符（该限定符不参与 Itanium 符号名，不影响测试校验的 `Fv_Vi()` 名称）。测试套件得以保留并全部通过：244 expected passes / 0 unexpected failures。
- **上游：** ltrace MR https://gitlab.com/cespedes/ltrace/-/merge_requests/112 （2026-09-30 提交，尚未合并）；nixpkgs 的 ltrace 定义尚未收录该修复：https://github.com/NixOS/nixpkgs/blob/nixos-unstable/pkgs/by-name/lt/ltrace/package.nix
- **移除条件：** ltrace 上游合并该修复且 nixpkgs 收录（或 nixpkgs 改用 ltrace 0.8.1 等其他方式修复），使默认 `doCheck = true` 下构建可通过。
- **复查方法：** 删除该覆盖后运行：

  ```fish
  nix build .#nixosConfigurations.mooling-laptop.pkgs.ltrace --no-link
  ```

  构建成功（或该输出已能从二进制缓存取得）即可移除本覆盖。

## 已解除的临时构建绕过

### OBS 的 NVENC 和 Quick Sync 覆盖

- **已移除：** `modules/optional/obs.nix` 使用默认 OBS 包及已配置的插件。原版 OBS 33.0.3 的 NVENC 探测程序已包含 `/run/opengl-driver/lib`，在本机返回 `nvenc_supported=true`（[nixpkgs#382666](https://github.com/NixOS/nixpkgs/issues/382666)）。
- **Quick Sync：** `hosts/mooling-laptop/gpu.nix` 提供 `vpl-gpu-rt`。未设置 `ONEVPL_SEARCH_PATH` 时，oneVPL 硬件会话创建成功。要验证录制，可运行 `env -u ONEVPL_SEARCH_PATH obs` 并用 Quick Sync 短录一段。若再次出现 `MFX_ERR_NOT_FOUND`，可尝试仅为 OBS 的启动器设置默认值 `${vpl-gpu-rt}/lib`，无需重编 OBS。

### VTK 9.5 的 PEGTL 模块改名

- **原处理：** `vtk_9_5` 覆盖替换了 `postPatch`，仅在 VTK 9.6 及以上版本对 PEGTL 模块改名。
- **解除原因：** 锁定的 Nixpkgs 已包含[上游修复](https://github.com/NixOS/nixpkgs/commit/00718d4899)。在 VTK 9.5.2 上，旧覆盖将 `postPatch` 清空，导致构建时没有按 HDF5 2.3.0 的要求把 `HDF5_IS_PARALLEL` 替换为 `HDF5_PROVIDES_PARALLEL`，CMake 配置失败。
- **验证：** 运行 `nix eval --raw .#nixosConfigurations.mooling-laptop.pkgs.vtk_9_5.postPatch` 检查 HDF5 变量替换，再运行 `nix build --no-link .#nixosConfigurations.mooling-laptop.config.system.build.toplevel` 验证整机构建。

### `face-recognition-models` 的 Python 3.14 `pkg_resources` 兼容性

- **原处理：** 在 `flake.nix` 的 `pythonPackagesExtensions` 覆盖中，将 `pkg_resources.resource_filename` 替换为 `importlib.resources.files`。
- **解除原因：** 更新后的 Nixpkgs 包定义已原生应用相同修复；继续执行本地 `--replace-fail` 会因旧代码已不存在而在 `patchPhase` 失败。
- **移除提交：** `69d1b85`（`fix: remove obsolete face-recognition-models pkg_resources override`）。
- **验证：** 完整系统闭包构建成功，`sudo nixos-rebuild switch` 已通过。

### `pdal` 与 GDAL 3.13 的元数据 API 兼容性

- **原处理：** 在 `flake.nix` 中采用 PDAL 上游提交 `eb7220a` 的元数据 API 修复。
- **解除原因：** Nixpkgs 的 `pdal 2.10.2` 已包含等效修复，继续应用覆盖会因目标代码不存在而在 `patchPhase` 失败。
- **移除提交：** `7ff1f8e`（`fix: remove obsolete pdal patch`）。
- **验证：** PDAL 的 143 项测试及完整系统闭包构建通过，`mooling-laptop` 配置切换成功。

### 最小特性 GDAL 的 Zarr 分片缓存测试

- **原处理：** 在 `flake.nix` 中为 `gdal-minimal` 跳过不满足 `netCDF` 前置条件的 Zarr 测试。
- **解除原因：** 当前 Nixpkgs 的标准 `gdal-minimal 3.13.2` 已有官方二进制缓存；移除覆盖后系统 dry-run 直接获取该缓存，不再触发本地 GDAL/VTK 编译。
- **验证：** 移除覆盖后 dry-run 显示 `gdal-minimal`、VTK、OpenCV、PDAL 和 Howdy 均为缓存下载项。

### `vtk` 与 GDAL 3.13 的元数据 API 兼容性

- **原处理：** 在 `flake.nix` 中为 VTK 添加 GDAL 3.13 元数据类型的条件编译补丁。
- **解除原因：** 当前 Nixpkgs 的标准 `vtk 9.5.2` 已有官方二进制缓存；移除覆盖后系统 dry-run 不再计划本地 VTK 编译。
- **验证：** `cache.nixos.org` 对标准 VTK、GDAL、OpenCV、PDAL 和 Howdy 路径均返回 `200`，移除覆盖后的 dry-run 仅计划缓存获取。

## 外部功能补丁

### `qt6ct-kde` 的 KColorScheme 支持

- **位置：** `overlays/qt6ct-kde.nix`，由 `modules/home/defaults/theme.nix`（安装 qt6ct 本体）、`modules/desktop/dms/ui.nix`（`platformTheme.name` 与 `QT_QPA_PLATFORMTHEME_QT6`）和 `modules/optional/wine.nix`（`QT_PLUGIN_PATH`）共同使用。
- **目的：** 为 `qt6ct` 加入 `kconfig`、`kcolorscheme`、`kiconthemes` 构建依赖，并应用 Arch AUR `qt6ct-kde` 的 shenanigans 补丁，使 Qt 配色方案能够使用 KDE 的 `KColorScheme` 支持。DMS 生成的 `DankMatugen.colors` 依赖该能力；覆盖必须位于全局，否则 Niri 实际加载的原生 Qt6ct 平台插件会回退为浅色。
- **相关提交：** `d4c18f6`（`fix: use qt6ct-kde patch instead of vanilla qt6ct`）。
- **补丁来源：** 固定为 AUR `qt6ct-kde` 提交 [`8c1003e`](https://aur.archlinux.org/cgit/aur.git/plain/qt6ct-shenanigans.patch?h=qt6ct-kde&id=8c1003e13b7e7545e717273e0716f095f195bd13)。原 URL 指向可变分支头，2026-08-18 上游更新补丁后触发固定输出哈希不匹配；更新后的补丁仍针对 `qt6ct 0.11`，保留 KColorScheme、KConfig 和 KIconThemes 集成。
- **移除条件：** Nixpkgs 的 `qt6ct` 包已原生包含等效补丁和 KDE 依赖，或上游 `qt6ct` 已正式提供等效功能；删除前需确认 DMS 浅色和深色主题切换后的 Qt 应用配色正确。
- **复查方法：** 更新输入后检查 Nixpkgs 包定义：

  ```fish
  nix edit nixpkgs#qt6Packages.qt6ct
  ```

  若功能已上游化，删除此 `overrideAttrs`，构建系统后在图形会话中切换 DMS 主题验证。

## 配置例外与兼容层

### Chrome 在 KDE 下改用 libsecret 密钥后端

- **位置：** `apps/google-chrome.nix` 的 `google-chrome.override { commandLineArgs = "--password-store=gnome-libsecret"; }`。
- **影响：** Chrome/Chromium 在 Linux 上**按桌面环境自动挑选加密后端**。`FreedesktopSecretKeyProvider::GetKey()` 用 `--password-store` 的值分支，未给定时才调 `base::nix::GetDesktopEnvironment()`：`KDE`（配合 `KDE_SESSION_VERSION=6`）走 `org.kde.kwalletd6` 的 `Chrome Keys/Chrome Safe Storage`，而 niri 不匹配任何枚举、落进 `DESKTOP_ENVIRONMENT_OTHER`，走 `org.freedesktop.secrets`（gnome-keyring）的 `Chrome Safe Storage`（`freedesktop_secret_key_provider.cc:206-247`、`base/nix/xdg_util.cc:94-149`）。

  两个后端**各自独立随机生成 16 字节密钥**（读不到就在各自的库里新造一把），但派生算法与数据前缀完全相同（PBKDF2-HMAC-SHA1 迭代 1 次、salt `saltysalt`、AES-128-CBC、tag `v11`）。于是「换桌面」不会覆写数据，只是同一份 profile 去读另一把钥匙：令牌解不开（`token_service_table.cc` 报 `Failed to decrypt token for service AccountId-…`），Chrome 要求重新登录；切回原桌面又能解开，因为失败路径只返回 `std::nullopt`、不写回。本机实测 47 个 cookie 由 KWallet 那把解开、340 条 `Login Data` 与 `AccountId-…` 令牌由 gnome-keyring 那把解开，两把互不可解。

  钉死 `gnome-libsecret` 后两个桌面共用同一把钥匙。前提在该仓库已具备：`modules/system/keyring.nix` 在所有桌面层下都 `services.gnome.gnome-keyring.enable = true`，并把 `org.freedesktop.impl.portal.Secret` 指向 gnome-keyring。
- **为何不用其他值：** `basic` 会让 `v11` 数据（含全部已存密码）**永久不可解**，不可用；`kwallet6` 反向固定也可行，但那样 niri 一侧必须自行保证 KWallet 可达。另外 `gnome` / `gnome-keyring` 这两个值**当前代码已不再识别**（会打印 `Unknown password store:` 后回退自动探测），必须写 `gnome-libsecret`。
- **上游：** Chromium 按设计如此，非缺陷：[`docs/linux/password_storage.md`](https://chromium.googlesource.com/chromium/src/+/main/docs/linux/password_storage.md)（"Chromium chooses which store to use automatically, based on your desktop environment."）；下游同类报告 [brave#12088](https://github.com/brave/brave-browser/issues/12088)（`wontfix`）、[KDE bug 489493](https://bugs.kde.org/show_bug.cgi?id=489493)（与本文症状一致）。上游正在推进 portal 后端（`kDbusSecretPortal` 已默认开启）以取代这两个后端，但 `kSecretPortalKeyProviderUseForEncryption` 至今仍默认关闭，portal 密钥只用于解密、不参与加密，**因此不能靠它绕过本问题**。
- **移除条件：** 上游让 Chromium 在 Linux 上不再按桌面环境切换后端（例如 portal 后端全面接管并统一密钥来源），或 nixpkgs 的原生 `google-chrome` 包装已自带等效的固定参数。
- **复查方法：** 在 KDE 会话下确认 Chrome 实际走的是 libsecret。临时 profile 复现（不改动真实 profile）：

  ```fish
  # 应输出 tokens=1 / fails=0；去掉 --password-store 则退化为 tokens=0 / fails=1
  env -u DESKTOP_SESSION -u KDE_FULL_SESSION -u KDE_SESSION_VERSION XDG_CURRENT_DESKTOP=KDE \
    google-chrome --user-data-dir=/tmp/probe --no-first-run \
    --enable-logging=stderr --v=1 --headless=new about:blank 2>&1 \
    | grep -E 'number of tokens loaded|Failed to decrypt token'
  ```

  注意 `GetDesktopEnvironment()` 会读 `DESKTOP_SESSION`、`KDE_FULL_SESSION`、`KDE_SESSION_VERSION` 与 `GNOME_DESKTOP_SESSION_ID`，只改 `XDG_CURRENT_DESKTOP` 复现不出 KDE 分支，必须像上面那样先清掉它们。确认包装器已注入参数：

  ```fish
  grep -o -- '--password-store=[a-z0-9-]*' (readlink -f (command -v google-chrome))
  ```

### qtkeychain 在 KDE 下改用 libsecret 密钥后端

- **位置：** `modules/home/defaults/ssh.nix` 的 `systemd.user.sessionVariables.QTKEYCHAIN_BACKEND = "libsecret"`。
- **影响：** `ksshaskpass` 通过 qtkeychain 存取口令，而 qtkeychain 的 `detectDesktopEnvironment()` / `getKeyringBackend()`（`keychain_unix.cpp`，源码注释写明 "the following detection algorithm is derived from chromium, licensed under BSD, see base/nix/xdg_util.cc"）与 Chromium 是**同一套探测逻辑**：`XDG_CURRENT_DESKTOP=KDE` 且 `KDE_SESSION_VERSION=6` 时优先选 `org.kde.kwalletd6`，其余情况（niri 不匹配任何枚举、落进 `DesktopEnv_Other`）在 `LibSecretKeyring::isAvailable()` 通过后选 libsecret。该探测结果缓存在静态变量里、只求值一次，因此会话级设置即可全面生效。

  `ksshaskpass` 写入的条目用 `org.qt.keychain` schema，属性为 `server=ksshaskpass`、`user=<私钥路径>`、`type=plaintext`，实际存放在 `~/.local/share/keyrings/login.keyring`。切到 KDE 后 qtkeychain 转去 KWallet 的同名文件夹查找，那里没有该条目，于是每次都退回弹框，SSH key 自动解锁失效。钉死 libsecret 后两个桌面共用 gnome-keyring 里的同一份口令；前提由 `modules/system/keyring.nix` 提供（所有桌面层都启用 gnome-keyring，并由 PAM 解锁 login keyring）。
- **为何不用其他值：** `QTKEYCHAIN_BACKEND` 仅识别 `libsecret` / `gnome` / `kwallet4` / `kwallet5` / `kwallet6`；反向钉死 `kwallet6` 也可行，但那样 niri 一侧必须自行保证 KWallet 可达（niri 下并未启动 KWallet）。不设置该变量就只能去改桌面探测结果，不可行。注意这是**会话级**设置，同样影响其他链接 qtkeychain 的程序（kate / plasma-nm / kmailtransport / kdepim-runtime / krdp / kldap / ktextaddons）：落地时 KWallet 内只有 Chrome 的两条记录（且 Chrome 已改走 libsecret），无实际迁移成本。
- **上游：** qtkeychain 按设计跟随桌面环境，非缺陷：[`qtkeychain/keychain_unix.cpp`](https://github.com/frankosterfeld/qtkeychain/blob/master/qtkeychain/keychain_unix.cpp)。nixpkgs 的 `qtkeychain` 构建时固定链接 libsecret、且没有 KWallet 开关，包级无法指定后端。
- **移除条件：** qtkeychain 不再按桌面环境自动选择后端，或 nixpkgs 提供构建期指定后端的开关。
- **复查方法：** 在 KDE 会话下应能直接解锁（无弹框）：

  ```fish
  # 应输出 QTKEYCHAIN_BACKEND=libsecret，且下面一条命令无需输入口令即 keys=1
  systemctl --user show-environment | grep QTKEYCHAIN_BACKEND
  ssh-add ~/.ssh/key-mooling-laptop; and ssh-add -l | grep -c SHA256:
  ```

  反向对照：临时用 `env QTKEYCHAIN_BACKEND=kwallet6 ssh-add ~/.ssh/key-mooling-laptop` 应超时且 `keys=0`。

### Element Desktop 在 niri 下改用 libsecret 密钥后端

- **位置：** `apps/element-desktop.nix` 的 `element-desktop.override { commandLineArgs = "--password-store=gnome-libsecret"; }`。
- **影响：** Element Desktop 是 Electron 应用，而 Electron（Chromium）在 Linux 上按桌面环境挑选密钥环后端，探测逻辑与上一条 Chrome 同源（`base/nix/xdg_util.cc`）。niri 不匹配任何枚举、落进 `DESKTOP_ENVIRONMENT_OTHER`，Chromium 拿不到后端名，`safeStorage.getSelectedStorageBackend()` 返回 `basic_text`。Element 1.12.30 的 `Store.chooseBackend()`（打包产物为 `app.asar` 内的 `/lib/store.js`）先调 `safeStorage.setUsePlainTextEncryption(true)`，这会让 `isEncryptionAvailable()` 返回 true，于是它不判定为「无加密可用」，而是判定为「有后端但只能明文」；首次启动尚无 `safeStorageBackend` 记录时进入 `consultUserConsentDegradedMode("basic_text")`，弹出 "System unsupported / Your system has an unsupported keyring meaning the database cannot be opened."。选「取消」即退出，数据库从不创建（`~/.config/Element` 下没有 `IndexedDB`）。

  此时密钥环本身完全正常：`gnome-keyring-daemon` 持有 `org.freedesktop.secrets`，login keyring 已由 PAM 解锁（`gkr-pam: gnome-keyring-daemon started properly and unlocked keyring`），libsecret 0.21.7 就在 Electron 二进制的 RUNPATH 内，缺的只是后端名。
- **当前处理：** 钉死 `--password-store=gnome-libsecret`。nixpkgs 的 `element-desktop` 支持 `commandLineArgs`，参数附加在包装器末尾、`app.asar` 之后，Chromium 仍会解析。本机实测：默认环境返回 `basic_text`，加该开关后返回 `gnome_libsecret`，Element 正常创建 `IndexedDB`，并把 `"safeStorageBackend": "gnome_libsecret"` 写进 `electron-config.json`。
- **为何不用其他值：** 与 Chrome 同理，只能写 `gnome-libsecret`；`basic` 正是弹框里 "Use weaker encryption" 那条降级路径，会让数据库密钥以明文存放。反方向把会话的 `XDG_CURRENT_DESKTOP` 改成 GNOME 同样有效（实测两者都返回 `gnome_libsecret`），但那会改变会话内所有按桌面环境探测的程序，范围过大。
- **上游：** Electron `safeStorage` 文档（弹框正文引用的那一节）：https://www.electronjs.org/docs/latest/api/safe-storage#safestoragegetselectedstoragebackend-linux ；Element 源码注释引用的两个上游报告：[electron#39789](https://github.com/electron/electron/issues/39789)、[vscode#185212](https://github.com/microsoft/vscode/issues/185212)。Chromium 侧按设计如此，理由见上一条。
- **移除条件：** Electron/Chromium 不再按桌面环境决定 Linux 密钥环后端（或 niri 被识别），或 Element 不再因 `basic_text` 阻塞启动。
- **复查方法：** 确认包装器已注入参数，并确认 Element 记录的后端：

  ```fish
  grep -o -- '--password-store=[a-z0-9-]*' (readlink -f (command -v element-desktop))
  grep -o '"safeStorageBackend": "[a-z_]*"' ~/.config/Element/electron-config.json
  ```

  第二条应输出 `"safeStorageBackend": "gnome_libsecret"`。想在不碰真实 profile 的前提下复现，可改临时目录启动：`env XDG_CONFIG_HOME=/tmp/element-probe element-desktop`，随后检查 `/tmp/element-probe/Element/electron-config.json` 与其中是否出现 `IndexedDB`。

### Firebat T5K 的 tuxedo-drivers 兼容白名单

- **位置：** `overlays/tuxedo-firebat.nix` 的 `linuxPackages_latest` 覆盖（内嵌补丁与 udev 规则非空检查），以及 `hosts/mooling-laptop/default.nix` 的驱动配置。锁定的 nixpkgs 已提供 4.25.0 与正确的 udev 规则路径，故已移除原先的版本和路径覆盖。
- **影响：** Firebat T5K 与 Clevo 键盘协议兼容，但上游 `tuxedo-drivers` 的 DMI 安全门默认只接受 TUXEDO 机型；覆盖仅加入 `Firebat Computer` + `T5K Series` 的精确匹配。默认亮度行为保持由驱动/硬件决定，不声明式强制关闭。
- **上游：** https://gitlab.com/tuxedocomputers/development/packages/tuxedo-drivers
- **移除条件：** 上游兼容性表原生接受该 DMI 组合；移除前验证 `tuxedo_keyboard`、`clevo_acpi` 和 `/sys/class/leds/rgb:kbd_backlight` 在干净启动后可用。
- **复查方法：** 检查上游兼容性表是否已有该 DMI 条目，然后运行 `cat /sys/class/leds/rgb:kbd_backlight/{brightness,max_brightness}`。

### 外部内核模块的 `$(MAKEFLAGS)` 透传与 depmod 绕过

- **位置：** `overlays/tuxedo-firebat.nix` 里的 `installFlags`，以及 `overlays/v4l2loopback-no-depmod.nix`。
- **影响：** nixpkgs 自 `c736bb8b`（linux: generate deterministic module signatures and certificates）起把 `cmd_sign=${kmodigest} $(space)$@` 放进内核的 `commonMakeFlags`，外部模块的 `makeFlags` 随之带上这条含 `$(space)` 的值。`tuxedo-drivers` 的 `Makefile` 把 `$(MAKEFLAGS)` 显式拼进递归 make 命令行，导致 shell 语法错误。锁定版本的 nixpkgs 已在 `no-cp-usr.patch` 中删除三处显式透传，因此本地 `postPatch` 已移除，避免重复替换失败。
  同一批 nixpkgs 提交（`48c35672`，linux: keep enough to rebuild images from vmlinux）让 `System.map` 留在内核 dev 输出里，于是 `modules_install` 的外部模块路径不再跳过 `depmod`，`v4l2loopback` 与 `tuxedo-drivers` 的产出根目录会多出 `modules.alias`、`modules.dep`、`modules.devname` 等文件。`aggregateModules` 把各包合并进同一个 `lib/modules/<ver>/` 时，这些文件与真正的内核模块树同名，报 `buildEnv error: two given paths contain a conflicting subpath`。两个覆盖都用 `installFlags = [ "DEPMOD=true" ]` 关掉包内的 depmod：合并后的模块树由聚合器统一重建映射表，包内那次本就多余。
- **上游：** 签名部分 [nixpkgs#571181](https://github.com/NixOS/nixpkgs/pull/571181)；`System.map` 导致的 depmod 冲突见 [#576406](https://github.com/NixOS/nixpkgs/issues/576406)，`v4l2loopback` 的同类失败 [#575851](https://github.com/NixOS/nixpkgs/issues/575851)，修复 PR [#575861](https://github.com/NixOS/nixpkgs/pull/575861)；`tuxedo-drivers` 的 `$(MAKEFLAGS)` 报错见 [#576266](https://github.com/NixOS/nixpkgs/issues/576266)。
- **移除条件：** `v4l2loopback` 的修复 PR 合并进 lock 的 nixpkgs 后即可删掉 `overlays/v4l2loopback-no-depmod.nix`。`tuxedo-drivers` 的 `installFlags` 在 nixpkgs 自己处理外部模块 depmod 之后同样可以移除。
- **复查方法：** 确认两个包的产出根目录不再有映射表文件，且证书仍在：

  ```fish
  nix build .#nixosConfigurations.mooling-laptop.config.boot.kernelPackages.tuxedo-drivers --print-out-paths | read -l p
  ls $p/lib/modules/*/            # 应只有 updates
  find $p -name '*.ko.cer' | wc -l # 应与 .ko.xz 数量相同
  ```

  `v4l2loopback` 同样检查 `config.boot.kernelPackages.v4l2loopback` 的输出，并运行一次完整的 `nix build .#nixosConfigurations.mooling-laptop.config.system.build.toplevel`，确认 `aggregateModules` 不再报冲突。

### DMS 的可写 `adw-gtk3` 副本

- **位置：** `modules/desktop/dms/ui.nix` 的 `home.activation.installDmsAdwGtk3`。
- **影响：** DMS 的 `scripts/gtk.sh` 只在用户可写目录（`~/.local/share/themes/`、`~/.themes/`，以及 `system_theme_roots` 返回的其他用户目录）中查找 `adw-gtk3`，并在 GTK3 的样式表中原地注入 Matugen 色表（`is_user_theme_dir()` 显式排除只读路径，注释说明以 `^/usr` 判定会把 Nix store 路径误判为用户副本）。Home Manager 安装的 `adw-gtk3` 位于只读 Nix store，因而 DMS 无法就地修补；其 GTK3 补丁步骤以退出码 2 结束，随后不会调用将 `gtk-theme` 切换为 `adw-gtk3`/`adw-gtk3-dark` 的刷新逻辑，传统 GTK 应用会停留在浅色主题。
- **当前处理：** Home Manager 激活时仅在主题不存在时，将 Nix 包的两个变体复制到 `~/.local/share/themes/` 并授予用户写权限。之后目录完全由 DMS 管理；不使用 `home.file`，避免创建 DMS 无法修改的 store symlink。
- **上游：** [DMS GTK helper](https://github.com/AvengeMedia/DankMaterialShell/blob/master/quickshell/scripts/gtk.sh)，[DMS GTK 切换逻辑](https://github.com/AvengeMedia/DankMaterialShell/blob/master/quickshell/Common/Theme.qml)。
- **移除条件：** DMS 能通过 `XDG_DATA_DIRS` 使用 Nix store 中的主题，或停止原地修改 `adw-gtk3` 样式表。
- **复查方法：** 重建后切换一次 DMS 深浅色模式，确认 `dconf read /org/gnome/desktop/interface/gtk-theme` 分别返回 `'adw-gtk3-dark'` 和 `'adw-gtk3'`，并检查两个 `~/.local/share/themes/adw-gtk3*` 目录中的 CSS 末尾含有 `BEGIN DMS OVERRIDE`。

### Niri 下 `xdg-desktop-portal` 的深浅色状态同步

- **位置：** `modules/desktop/dms/xdg-portals.nix`、`modules/desktop/noctalia/xdg-portals.nix`（通用首选项和 KDE 定义）以及 `modules/desktop/noctalia/compositor/niri/xdg-portals.nix`（GNOME 定义）。
- **影响：** 桌面 shell 会通过 dconf 写入 `org.gnome.desktop.interface color-scheme`（DMS 自己写入，Noctalia 则由其 gtk3/gtk4 模板的 `apply.sh` 同步），但 `xdg-desktop-portal 1.22` 可同时加载 GTK、GNOME 和 KDE 的 `Settings` 后端，导致门户向 QQ、Telegram、Zen 等应用报告与桌面相反的深浅色状态。
- **当前处理：** 在通用和 Niri 门户配置中将 `org.freedesktop.impl.portal.Settings` 固定为 GTK；同时从用户优先级的 GNOME/KDE portal 定义中去除该接口，仅保留 GTK 作为 Settings 提供方。原定义直接由当前 Nix 包读取，避免手工复制后随上游接口列表漂移。
- **上游：** xdg-desktop-portal [#2033](https://github.com/flatpak/xdg-desktop-portal/issues/2033)，修复 PR [#2048](https://github.com/flatpak/xdg-desktop-portal/pull/2048)；相关 DMS/Niri 报告 [#2140](https://github.com/AvengeMedia/DankMaterialShell/issues/2140)。
- **移除条件：** 使用的 `xdg-desktop-portal` 已包含 #2048 的等效修复，且移除两个用户 portal 定义后，DMS 深色时门户仍返回 `uint32 1`、浅色时返回 `uint32 2`，并且应用能动态收到切换通知。
- **复查方法：** 临时移除两个 `xdg.dataFile` 条目后，重建并重启 `xdg-desktop-portal`；用下列命令分别在 DMS 的深色和浅色模式下检查：

  ```fish
  gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.Read org.freedesktop.appearance color-scheme
  ```

### SSH 密钥口令存放在 login keyring 并随登录加载

- **位置：** `modules/home/defaults/ssh.nix`：`ssh-add-keyring` 用户单元、`ssh-keyring-askpass` 与 `ssh-keyring-store` 两个脚本。密钥本身仍是 `~/.ssh/key_<host>`，`services.ssh-agent` 保持不变。
- **影响：** Home Manager 的 `services.ssh-agent` 起的是纯内存的 OpenSSH agent，`SSH_AUTH_SOCK` 指向 `$XDG_RUNTIME_DIR/ssh-agent`，每个会话都是空的，带口令的密钥因此只能每次手输。当时本机还在跑 `gcr-ssh-agent`（`services.gnome.gcr-ssh-agent.enable` 默认跟随 `services.gnome.gnome-keyring.enable`），它在 `$XDG_RUNTIME_DIR/gcr/ssh` 后面又拉起一个 OpenSSH agent（`$XDG_RUNTIME_DIR/gcr/.ssh`），但实测并不把密钥写进 login keyring：`org.freedesktop.secrets` 里没有 ssh 条目，`login.keyring` 也不被改写，所以把 `SSH_AUTH_SOCK` 指过去仍然要重新输入口令。login keyring 本身在图形登录时就已解锁（`Locked = false`），因为 `dux-greeter` 的 PAM 栈带了 keyring 钩子，这一环没有问题。改用 oo7 之后 `gcr-ssh-agent` 已随 `services.gnome.gnome-keyring.enable = false` 消失，这段是当时的背景，见「密钥服务改用 oo7 替代 gnome-keyring」。
- **当前处理：** 保留 OpenSSH agent，新增 oneshot 单元 `ssh-add-keyring`（`Requires`/`After` `ssh-agent.service`，`Environment=SSH_AUTH_SOCK=%t/ssh-agent`，`WantedBy=default.target`），在登录后把 `~/.ssh/key_*` 逐个 `ssh-add` 进 agent。口令来源是 login keyring 里的 `secret-tool` 条目（属性 `service=ssh-key`、`key=<文件名>`）；ssh-add 只拿到提示文字、拿不到文件名，所以由循环经 `SSH_ADD_KEY_NAME` 传，askpass 脚本据此查询，配合 `SSH_ASKPASS_REQUIRE=force` 全程无交互。单次查询限时 10 秒，查不到只打印一行并跳过，单元仍然成功；已加载的密钥按 `.pub` 指纹跳过，重复激活不会堆叠重复身份。第一次存口令用 `ssh-keyring-store <文件名>`，它从终端读取后写入 keyring。
- **为何不换 `gcr-ssh-agent`：** 理由见上：实测不持久化，而且它已给每个会话多加一个 agent 进程。
- **上游：** OpenSSH `ssh-add` 的 `SSH_ASKPASS` 与 `SSH_ASKPASS_REQUIRE`；`libsecret` 的 `secret-tool`；nixpkgs 的 `services.gnome.gcr-ssh-agent` 模块。
- **移除条件：** `gcr-ssh-agent` 或任何 Secret Service 实现（现为 oo7）在 niri 会话里真正把密钥持久化进默认密钥环并在解锁后自动重装，即可删掉这个单元与两个脚本，改为把 `SSH_AUTH_SOCK` 指向该 agent 提供的 socket。
- **Fish 登录：** SSH 会话不继承 systemd 用户环境。Fish 由 NixOS 启用，未使用 Home Manager 的 [Fish 集成](https://github.com/nix-community/home-manager/blob/master/modules/misc/ssh-auth-sock.nix)，因此由 `fish/conf.d/ssh-agent-socket.fish` 在 `SSH_AUTH_SOCK` 为空时填入配置的代理套接字。若以后改由 Home Manager 初始化 Fish 且能保留转发的代理，即可移除该片段。
- **复查方法：** 登记口令后运行 `systemctl --user start ssh-add-keyring`，用 `ssh-add -l` 核对指纹。加载服务是一次性任务，即使跳过密钥也可能成功。用 `journalctl --user -b -u ssh-add-keyring` 查看跳过记录。在未转发代理的新 SSH 会话中，`echo $SSH_AUTH_SOCK` 应指向用户代理。不要通过打印已保存的口令来验证登记结果。

### 密钥服务改用 oo7 替代 gnome-keyring

- **位置：** `modules/system/keyring.nix`（系统模块，所有主机都导入）；`modules/desktop/kde-plasma/keyring.nix` 的 Secret 门户路由同步指向 `oo7-portal`。
- **影响：** gnome-keyring 的闭包是 `gnome-keyring` 375.7 MiB 加 `gcr_3` 364.8 MiB，而实际用到的只有「登录时解锁默认密钥环，`secret-tool` 读一条 SSH 口令」。`services.oo7.enable` 提供同一套 `org.freedesktop.secrets`：setcap 的 `oo7-daemon`、`Type=dbus` 的用户单元、`security.pam.services.login.oo7` 的登录解锁，以及承接 Secret 门户的 `oo7-portal`，闭包 `oo7-server` 与 `oo7-portal` 合计约 113 MiB。客户端（libsecret、Electron 的 `--password-store=gnome-libsecret`、qtkeychain）只认 D-Bus 接口，不需要改动。
- **两个必须一起改的 nixpkgs 默认值：** `programs.niri` 用 `lib.mkDefault true` 打开 `services.gnome.gnome-keyring.enable`，并把自己的 `xdg.portal.config.niri."org.freedesktop.impl.portal.Secret"` 写成 `"gnome-keyring"`。两个守护进程都占 `org.freedesktop.secrets`，只关其中一个会得到「密钥环永远解不开」或「门户指向已卸载的后端」，所以 `modules/system/keyring.nix` 写普通的 `false`（优先级高于 `mkDefault`），并对该门户键用 `lib.mkForce`。
- **解锁链路：** `pam_oo7` 把登录口令写进 `$XDG_RUNTIME_DIR/oo7-pam.sock`；若守护进程尚未启动，它会 fork `oo7-daemon-login` 先暂存口令，等 `oo7-daemon` 起来再交。因此 greetd 的 PAM auth 早于用户会话这个顺序不影响解锁，`/etc/pam.d/greetd` 的 `auth substack login` 与原来的 gnome-keyring 钩子走同一条路。
- **数据迁移：** `oo7-server` 存 `$XDG_DATA_HOME/keyrings/v1/`，沿用 libsecret 的文件格式，并会把 gnome-keyring 留在 `$XDG_DATA_HOME/keyrings/` 的密钥环迁移过去。切换前先 `cp -a ~/.local/share/keyrings ~/keyrings-backup`，因为迁移后切回 gnome-keyring 看不到旧数据。
- **上游：** [linux-credentials/oo7](https://github.com/linux-credentials/oo7)，见 `server/README.md` 的 Storage 与 Unlocking 两节、`pam/README.md` 的 socket 协议；nixpkgs 的 `services.oo7` 模块（`nixos/modules/services/desktops/oo7.nix`）。
- **移除条件：** 恢复 gnome-keyring 时，把 `modules/system/keyring.nix` 换回 `services.gnome.gnome-keyring.enable = true` 与 `gnome-keyring` 门户后端，并删掉 `config.niri` 那条 `mkForce`，让 nixpkgs 的默认值重新生效。
- **仅平板图形模式：** [oo7](https://github.com/linux-credentials/oo7/blob/0.7.3/server/src/service/mod.rs#L453-L475) 在 Wayland 下可能请求 GNOME 对话框，因此 `hosts/mooling-mipad5/default.nix` 向 D-Bus 注册 `gcr_3`。桌面或 oo7 自行提供对话框后移除注册。仅在 `passwd` 的 password 栈里把 `pam_unix` 改为 `requisite`，使成功后仍会执行 [pam_oo7](https://github.com/linux-credentials/oo7/blob/0.7.3/pam/src/lib.rs#L324-L402)。[Nixpkgs 的 PAM 顺序](https://github.com/NixOS/nixpkgs/blob/c4761e97a7a1219b83355ea42658cecc5f6d9b40/nixos/modules/security/pam.nix#L1440-L1527) 不再跳过该钩子时移除覆盖。管理员重置密码可能无法同步密钥环。
- **验证：** 在平板上，`busctl --user --activatable list | grep -F org.gnome.keyring.SystemPrompter` 应找到对话框服务，`grep '^password ' /etc/pam.d/passwd` 应显示 `requisite` Unix 在 `optional` oo7 之前。任一主机用密码重新登录后，`busctl --user get-property org.freedesktop.secrets /org/freedesktop/secrets/aliases/default org.freedesktop.Secret.Collection Locked` 应返回 `b false`。不要打印已存储的密钥。

### Fcitx5 Plasma 候选窗跟随桌面配色的同步（DMS 与 Noctalia）

- **位置：** `modules/desktop/dms/fcitx-theme-sync.nix`（`fcitx5-dms-theme-sync`）与 `modules/desktop/noctalia/fcitx-theme-sync.nix`（`fcitx5-noctalia-theme-sync`）的用户 service 与 path unit，各随所属桌面层加载。
- **影响：** Fcitx5 的实验性 `plasma` Classic UI 主题跟随 Plasma Shell 的 SVG 主题，而不读取桌面 shell 发布的门户深浅色或强调色；在 Niri 会话中它会回退到白色 `breeze-light` 和固定蓝色高亮。同步脚本监听本层 shell 写出的色表（DMS 是 `~/.local/share/color-schemes/DankMatugen.colors`，Noctalia 是它自己的 `kcolorscheme` 模板输出 `noctalia.colors`），根据同一文件的窗口背景亮度选择 `breeze-light` 或 `breeze-dark` 色表来组装私有主题；资源同时写入 Plasma 和 Fcitx 生成器的标准查找路径，并从该次色表读取选择前景/背景色来重着色候选项，最后调用 Fcitx `Controller1.Restart`。该接口与系统托盘的“重启”相同，会重新创建缓存 `NormalColor` 的 Classic UI，同时保留原实例的插件环境与输入法列表。这样不会因 shell 先写色表、后更新 dconf 而将浅色调色板配上深色背景，也不必手动重启输入法。两层生成的 Fcitx 主题目录都叫 `dms-plasma`：`~/.config/fcitx5/conf/classicui.conf` 是 Fcitx 自己写的运行时文件，其中 `Theme`/`DarkTheme` 已固定为这个名字，沿用它可以避免每次切换桌面都手改该文件；Noctalia 层只把内部使用的私有 Plasma SVG 主题命名为 `noctalia-fcitx-<mode>`。
- **上游没有 Fcitx5 模板：** Noctalia 5.6.0 的内置模板清单（`share/noctalia/assets/templates/builtin.toml`）只有终端、编辑器、合成器、GTK/Qt 与 KColorScheme 等 22 项，没有 fcitx5；官方文档全树搜 `fcitx` 无结果，社区模板与 260 个社区插件目录里也没有输入法主题，v5 同样没有 v4 那种用户自定义模板入口。二进制里唯一的 fcitx 代码是 `fcitx_status.cpp`，仅为顶栏的输入法状态指示。因此候选窗只能靠本脚本自行同步，数据源只能取 KColorScheme 模板的产物。
- **范围：** 只使用已由 `fcitx5-configtool` 引入的 `libplasma`、`kconfig` 与 `kcolorscheme` 库，以及只用于重着色候选项 PNG 的 ImageMagick；不会安装或启动 Plasma Shell、KWin 或其他 KDE 桌面服务。同步 service 不直接由 `graphical-session.target` 启动，而仅由 path unit 在 shell 写入色表后触发；DMS 层若同时把同步 service 作为 target 成员并声明 `After=dms.service`，systemd 会形成排序循环并丢弃 DMS 的启动任务。Noctalia 层对 `noctalia.service` 只用 `After` 排序，它不是 target 成员，因此没有这个问题。
- **选中候选词的文字颜色：** 候选词的文字颜色只由 `theme.conf` 的两个键决定：未选中用 `[InputPanel]` 的 `NormalColor`，选中用 `HighlightCandidateColor`（`inputwindow.cpp` 的 `table[highlight][type]`，`highlight` 为真时取后者）。生成器默认把两者写成同一个值，所以原本无需干预。此前脚本按「选中项用强调色」的想法把 `HighlightCandidateColor` 覆盖成选择前景色（强调色），但选中项背后的高亮块是 `highlight*.png` 这样一张 30% alpha 的位图叠在半透明面板上，实测合成底色远浅于纯强调色，深色桌面上强调色对它只有约 `1.7:1`，比修复前的白字还差。现改为让 `HighlightCandidateColor` 复用生成器算好的 `NormalColor`（用 `kreadconfig6` 按组读取，避免 `sed` 命中同名键），选中与未选中文字始终同色，深色主题白字、浅色主题黑字。实测四种组合（两层的深浅配色）最差 `5.2:1`，均过 WCAG AA；同一个值也用于候选词标签与注释（分别回退到 `HighlightCandidateText` 及其 60% alpha 版本）。**`HighlightColor` 与 `HighlightBackgroundColor` 不要跟着改**：它们服务 preedit 高亮（`TextFormatFlag::HighLight` 只由键盘引擎的客户端预编辑设置，且其 pango 背景是不透明的 `HighlightBackgroundColor`），那里强调色前景仍有约 `7:1`，因此继续用选择前景/背景色。注意 classicui 会跨配置重载缓存 `NormalColor`，改色依赖脚本末尾已有的 `Controller1.Restart`。
- **高分辨率（@Nx）资源的坑：** fcitx5 `5.1.23` 起支持按显示缩放加载高分辨率位图（[fcitx5#1688](https://github.com/fcitx/fcitx5/pull/1688)，`theme.cpp` 的 `loadScaledImages` / `findScaledImage`）：生成器按 `SupportedScale` 额外写出 `highlight@2x.png` 等变体，classicui 再用 `ceil(显示缩放)` 选图。笔记本 eDP-1 为 `scale 1.5`（`~/.config/niri/dms/outputs.kdl`，由 DMS 运行时管理；Noctalia 根据主机显示器声明生成自己的输出块），`ceil(1.5) = 2`，因此**实际生效的是 `@2x` 变体**，而非 `highlight.png`。修复前的 `mogrify` 只重着色 `highlight/highlight.png`，`@2x` 保持生成器原始的 breeze 蓝（`#3daee9`），表现为深浅色同步与强调色在候选窗上"失效"。现改为用 `highlight*.png` 通配逐个变体重着色。排查时注意：生成器的配色取自私有 Plasma 主题的 `colors` 文件，与 `~/.config/kdeglobals` 无关（已用注入实验证伪"KDE 遗留配置污染生成结果"的假设）。
- **移除条件：** 桌面 shell 提供原生 Fcitx5 模板（Noctalia 上游加入后即可删掉本层脚本），或 Fcitx5 的 Plasma 主题能直接根据 `org.freedesktop.appearance color-scheme` 选择浅/深资源。
- **复查方法：** 暂停 path unit 后切换 shell 深浅色，确认候选窗不再变化；恢复后运行本层的 service（`systemctl --user start fcitx5-dms-theme-sync.service` 或 `fcitx5-noctalia-theme-sync.service`），检查 `~/.local/share/fcitx5/themes/dms-plasma/panel.png` 的背景随模式切换。**同时检查 `@Nx` 变体**：`highlight.png` 与 `highlight@2x.png` 的中心像素必须同为用户强调色（`magick highlight@2x.png -format '%[pixel:p{100,100}]' info:`），只查 `highlight.png` 会漏掉本坑。**再核对高亮文字**：`kreadconfig6 --file ~/.local/share/fcitx5/themes/dms-plasma/theme.conf --group InputPanel --key HighlightCandidateColor` 必须与同组 `NormalColor` 相等（深色配置为 `#fcfcfc`、浅色为 `#232629`），若等于 `Colors:Selection/ForegroundNormal` 就说明又回到文字压在 30% alpha 高亮块上的低对比状态。切换桌面后（例如从 `kde-plasma` 回到 `dms`，或换到 `noctalia`）需手动跑一次该 service 刷新残留的主题文件。

### Niri 配色改用自定义模板而非上游 `niri` 内置模板（Noctalia 层）

- **位置：** `modules/desktop/noctalia/compositor/niri/niri-palette.kdl`（载荷副本）与同目录 `home.nix` 的自定义模板 `niri-colors`；消费方是 `niri-config.kdl` 开头的 `include "noctalia.kdl" optional=true`，`niri.nix` 在构建期渲染并校验它。
- **影响：** Noctalia 5.6.0 的内置 `niri` 模板（`share/noctalia/assets/templates/niri/`）除渲染调色板外还有副作用：`apply.sh` 会把 `include "noctalia.kdl"` 追加到 `$XDG_CONFIG_HOME/niri/config.kdl`，`undo.sh` 会删掉该 include 并 `rm -f` 调色板文件。主配置由 Home Manager 管理，不应由模板钩子改写。
- **当前处理：** 不启用该内置模板，把它的载荷原样复制为本层的 `niri-palette.kdl`，声明为不带钩子的自定义模板并输出到默认的 `~/.config/niri/noctalia.kdl`。niri 的 focus-ring、窗口边框、tab-indicator 与 recent-windows 高亮由此跟随配色。
- **界面里仍能重新打开它：** 内置模板的钩子会操作主配置与调色板，因此不要同时启用；运行时 `settings.toml` 可覆盖声明默认值。
- **两个易踩的坑：** 其一，niri 的相对 include 按**传给 niri 的那条路径所在目录**解析，而 Home Manager 装的是指向 store 的软链，实测解析基准是软链所在目录（`~/.config/niri/`）而非 store 里的真实文件所在目录，所以 `output_path` 与该 include 名必须对齐；构建期用「两个文件都就位时不得出现 `optional include not found`」断言这一点，因为可选 include 缺失只警告、退出码仍为 0，改名后会无声退回默认配色（`#7fc8ff` / `#505050` / `#9b0000`）。其二，模板引擎会对**整份文件**做词法分析，注释里的 `{{...}}` 也会被当成表达式，解析失败时它干脆不写文件，会话里不留任何错误，只能在构建期渲染一次才能发现。
- **切换桌面：** 两个桌面都由 Home Manager 管理 `config.kdl`。Noctalia 引用自己的主机、输出、配色和可选自定义文件，不加载 DMS 的可写片段。DMS 引用自己的 `hm.kdl` 和 `dms/` 文件。切换时不要删除用户覆盖或备份。
- **上游：** Noctalia 5.6.0 的 [内置模板目录](https://github.com/noctalia-dev/noctalia/tree/main/assets/templates/niri)（`niri.kdl` / `apply.sh` / `undo.sh`）；niri 的 [Include 文档](https://yalter.github.io/niri/Configuration:-Include.html)（`optional=true`、相对路径基准、缺失时监视并在文件出现后重载）。
- **移除条件：** 上游模板支持关闭主配置的 include 副作用，即可评估改回内置模板并删掉本层的载荷副本与自定义模板。
- **复查方法：** `nix build .#nixosConfigurations.vmware.config.system.build.toplevel` 应能渲染载荷并通过 `niri validate`；会话内 `ls -l ~/.config/niri/noctalia.kdl` 应有该文件且 `grep active-color` 为当前强调色（由壁纸生成，深色 `m3-content` 下为 `#bcc2ff`）；`journalctl --user -u niri | grep "optional include not found"` 在首次渲染后应为空；`niri msg action load-config-file` 后窗口边框颜色应随之更新。注意没有查询主题的 IPC，颜色只能用截图比对默认值判断。

### kitty 配色改用自定义模板而非上游 `kitty` 内置模板（Noctalia 层）

- **位置：** `assets/noctalia/kitty-palette.conf`（载荷副本）与同目录 `shell.nix` 里的自定义模板 `kitty-colors`；`kitty` 已从 `templates.builtin_ids` 移除。消费方是 `terminal.nix` 声明的 `include themes/noctalia.conf`。
- **影响：** Noctalia 5.6.0 的内置 `kitty` 模板 `apply.sh`（`share/noctalia/assets/templates/kitty/`）第 28 行无条件执行 `touch "$config_file"`，即 `~/.config/kitty/kitty.conf`，位置在 include 检查之前，且脚本带 `set -e`。Home Manager 把该文件装成指向 store 的只读符号链接，`touch` 因此以 `权限不够` 失败，`set -e` 让整个钩子在这里中止：include 检查与改写都不会发生，末尾的 `pkill -USR1 kitty` 也执行不到。日志表现是每次换配色都出现 `hook failed with exit code 1: touch: 无法 touch '~/.config/kitty/kitty.conf'`。与 `alacritty`、`ghostty` 的内置模板不同，那两个脚本先 `cmp -s` 再决定是否写，include 已存在时什么都不做，所以在只读配置下可以正常工作；kitty 是唯一一个先 `touch` 的。
- **当前处理：** 不启用内置 `kitty` 模板，把它的载荷（`templates/kitty/kitty.conf`，内容只有 16 个 `color*` 与若干 `cursor`/`background`/tab 颜色占位符）原样复制为 `kitty-palette.conf`，声明为等价的自定义模板 `kitty-colors`，`output_path` 直接指向 `$XDG_CONFIG_HOME/kitty/themes/noctalia.conf`，不带任何 hook。include 本来由 `terminal.nix` 的 `programs.kitty.extraConfig` 声明，因此唯一缺的是主题文件本身。副作用：失去上游钩子的 `pkill -USR1 kitty`，换配色后运行中的 kitty 窗口要等下一次配置重载（新窗口或 `ctrl+shift+,`）才变色。
- **为何不直接给上游脚本打补丁：** 最小改动是把 `touch "$config_file"` 换成 `[ -e "$config_file" ] || touch "$config_file"`，但 noctalia 是 C++ 包，改 `postInstall` 会让推导哈希变化、丢掉 cache.nixos.org 的二进制缓存，本机必须从头编译；而选择 nixpkgs 版本 `noctalia` 的理由正是缓存命中（见决策 10）。自定义模板是纯配置改动，不触发编译。等上游把 `touch` 改成条件式（或接受只读配置）就能删掉副本改回内置模板。
- **界面里仍能重新打开它：** 与 `niri` 一样，`builtin_ids` 只对没有 `settings.toml` 的新设备生效。本机 `~/.local/state/noctalia/settings.toml` 里若有 `kitty`，需在设置界面模板页取消勾选；取消时跑 `undo.sh`，它要先改写只读的 `kitty.conf`，所以会以 `权限不够` 报错，但 `rm -f` 主题文件那一步在它之后，因此什么都不会被删，随后的渲染由 `kitty-colors` 正常完成。
- **上游：** Noctalia 5.6.0 的 [内置模板目录](https://github.com/noctalia-dev/noctalia/tree/main/assets/templates/kitty)（`kitty.conf` / `apply.sh` / `undo.sh`）；kitty 的 [include 文档](https://sw.kovidgoyal.net/kitty/conf/)（相对路径、文件缺失只告警）。
- **移除条件：** 上游 `apply.sh` 不再无条件 `touch` 应用配置（或输出路径与 include 管理可分离），即可改回内置模板并删掉 `kitty-palette.conf`、`kitty-colors` 与对应的 `xdg.configFile` 条目。
- **复查方法：** `nix build .#nixosConfigurations.mooling-laptop.config.home-manager.users.mooling.xdg.configFile."noctalia/config.toml".source` 后检查 `builtin_ids` 不含 `kitty` 且存在 `[theme.templates.user.kitty-colors]`；会话内 `journalctl --user -u noctalia --since -10min | grep 'templates/kitty'` 应无输出；切换深浅色后 `~/.config/kitty/themes/noctalia.conf` 的 `background` 行应随之变化；`grep -c 'include themes/noctalia.conf' ~/.config/kitty/kitty.conf` 应为 1。

### Neovim 配色由自定义模板投递，社区 `neovim` 模板不启用（Noctalia 层）

- **位置：** `assets/noctalia/nvim-palette.lua`（载荷）与同目录 `shell.nix` 里的自定义模板 `nvim-palette`；`neovim` 已从 `templates.community_ids` 移除。消费方是 NvCfg 的 `lua/extraConfig.lua`。
- **影响：** 社区模板 [community-templates/neovim](https://github.com/noctalia-dev/community-templates/tree/main/neovim) 面向原生 Neovim：`output_path` 写死为 `$XDG_CONFIG_HOME/nvim/lua/matugen.lua`，`apply.sh` 检测到 lazy.nvim 后会新建 `lua/plugins/base16.lua` 装 `RRethy/base16-nvim` 并调用 `matugen.setup()`，也就是让 base16-nvim 接管配色。本仓库的 Neovim 跑在 NvChad 上，tabufline、statusline、nvdash 与所有插件配色都挂在 base46 的集成高亮组（`TbFill`、`TbBufOff` 等）上，换掉 base46 等于这些组全部失去定义。此外 `~/.config/nvim` 是 Home Manager 每次激活整体复制的 store 副本，模板写进去的文件会被下次激活抹掉、再由下一次渲染重建，不属于声明式管理。
- **当前处理：** 改为自定义模板 `nvim-palette`，载荷是纯替换的 m3 角色表，写到 `$XDG_STATE_HOME/nvim/desktop-palette.lua`（state 目录不由 Home Manager 占用）。NvCfg 读该文件，只取 `surface` 交给 base46 的 `theme_set_bg`，由它重算 `black`、`black2` 与 `one_bg` 斜坡，因此编辑器面板跟随桌面，而语法色相仍是 chadrc 里那套内置主题。`post_hook` 只做 `pkill -SIGUSR1 nvim`，NvCfg 注册了同名信号处理器，运行中的编辑器当场换色，不需要重启。表里其余角色（`on_surface`、`outline`、`primary` 等）目前没有消费方，留给「整套调色板替换内置主题」的后续步骤。
- **为何不直接用社区模板的输出：** 它的 Lua 模块把 hex 值嵌在 `base16-colorscheme.setup({...})` 调用里，只能整段执行，抽取颜色需要解析代码；而它需要的 base16-nvim 与 NvChad 的 base46 是互斥的两套配色体系。
- **上游：** [community-templates 的 neovim 目录](https://github.com/noctalia-dev/community-templates/tree/main/neovim)；[base46 的 `theme_set_bg`](https://github.com/NvChad/base46)。
- **移除条件：** 社区模板提供可配置的输出路径并支持 base46（而不是只支持 base16 色彩体系），即可改回社区模板并删掉 `nvim-palette.lua`、`nvim-palette` 与对应的 `xdg.configFile` 条目。
- **复查方法：** `nix build .#nixosConfigurations.mooling-laptop.config.home-manager.users.mooling.xdg.configFile."noctalia/config.toml".source` 后应存在 `[theme.templates.user.nvim-palette]` 且 `community_ids` 不含 `neovim`；离线渲染一次载荷（`noctalia theme ~/.local/share/wallpapers/wallpaper-light.png --scheme m3-content --default-mode light -r ./assets/noctalia/nvim-palette.lua:/tmp/p.lua`）后 `surface` 应与 `grep window_bg_color ~/.config/gtk-3.0/noctalia.css` 同值；会话内 `~/.local/state/nvim/desktop-palette.lua` 应存在，Neovim 里 `:lua print(vim.inspect(vim.api.nvim_get_hl(0, { name = "NvimTreeNormal" }).bg))` 的十进制值应等于该 `surface`，换配色后不重启编辑器也应变。

### 深浅色切换时由钩子同步壁纸（Noctalia 层）

- **位置：** `modules/desktop/noctalia/theme-auto.nix` 的 `hooks.started` 与 `hooks.theme_mode_changed`；坐标由主机声明，未声明时默认深色，壁纸图由 `modules/home/defaults/theme.nix` 安装。
- **影响：** Noctalia 5.6.0 的壁纸与主题是两个独立服务。`theme.mode = "auto"` 按日出日落翻转调色板，但壁纸路径只在三个地方被写入：图形选择器、`switchWallpaperTo()`，以及可选的轮播自动化（`[wallpaper.automation] enabled`，默认关闭）；`wallpaper.directory_light` / `directory_dark` 只决定这两处挑图的**目录**，不参与应用。因此模式翻转后调色板随新壁纸重新生成，屏幕上的图却仍是旧的那张，深浅两张壁纸无法只靠声明式配置切换。`[wallpaper.default]` 只有一个 `path` 键，没有 `path_light` / `path_dark` 之类的成对配置。
- **当前处理：** 钩子脚本向运行中的 shell 查询**已解析**的模式（`noctalia msg theme-mode-get` 返回 `light` 或 `dark`，`auto` 不会被原样返回），据此在两张图之间挑选，再用 `noctalia msg wallpaper-set` 应用。两个钩子缺一不可：`theme_mode_changed` 的环境里有 `NOCTALIA_THEME_MODE`（管理器在 fork 之后才 unset，子进程读得到），但它在**启动时不触发**，因为该回调要求「已知上一个模式」，会话的首次解析没有上一个模式；`started` 恰好补上登录时的同步（它在 IPC 初始化之后触发），且不带环境变量，所以脚本回落到查询运行中的 shell。应用前先与 `wallpaper-get` 比对，路径相同就直接退出，避免无谓地写 `settings.toml`。`noctalia` 以 store 绝对路径调用，不依赖钩子继承到的 `PATH`。
- **已知副作用：** `wallpaper-set` 会把结果持久化到 `~/.local/state/noctalia/settings.toml`（`[wallpaper.default]`、`[wallpaper.last]` 与逐输出的 `[wallpaper.monitors.<connector>]`），而该文件优先级高于本层的 `config.toml`。所以图形界面里手动选的壁纸会在下一次模式翻转时被覆盖，这是选择「用钩子强制切换」时接受的取舍；不接受就只能放弃自动换图。
- **上游：** Noctalia 5.6.0 的壁纸服务与主题服务（`src/shell/wallpaper/`、`src/theme/`）；钩子种类与触发条件见官方文档的 Hooks 一节。上游尚未提供「模式变化时重新应用壁纸」或按模式成对声明壁纸的能力。
- **移除条件：** 上游让模式切换自动重新应用与当前模式匹配的壁纸（例如 `[wallpaper]` 增加成对的深浅路径，或主题服务在翻转调色板时一并切换壁纸图），即可删除 `theme-auto.nix` 里的两个 hook，只保留坐标。
- **复查方法：** 会话内临时改模式验证同步（会写 `settings.toml`，试完记得改回 `auto`）：

  ```fish
  noctalia msg theme-mode-get            # 当前解析结果
  noctalia msg theme-mode-set light      # 触发 theme_mode_changed
  noctalia msg wallpaper-get             # 应为 wallpaper-light.png
  noctalia msg theme-mode-set auto
  ```

  钩子改到 `started` 的登录同步只能靠重启会话验证：`journalctl --user -u noctalia | grep -i hook` 不应出现 `hook '...' command failed`，`noctalia msg wallpaper-get` 应与当时 `theme-mode-get` 的结果对应。修复本条后 `[theme] mode` 残留值仍需人工清一次（见 CONTEXT.md「Automatic theme and wallpapers」）。

### Noctalia 设置界面的改动按项固化进 `config.toml`（Noctalia 层）

- **位置：** `modules/desktop/noctalia/shell.nix` 的 `programs.noctalia.settings`（外观与控件偏好）与 `theme-auto.nix` 的 `location`。
- **影响：** 设置界面把改动写进 `~/.local/state/noctalia/settings.toml`，该文件在 `~/.config/noctalia/*.toml` 之后读取并逐键覆盖，因此界面改动只留在改过的那台机器上，换机或重装即丢失。而界面写出的常常是整个控件块的完整快照，照抄会把与上游默认相同的键一起固化，还会把运行时状态（当前壁纸、状态文件版本号）一起钉死，所以仍按项筛选。
- **当前处理：** 只固化「与上游默认不同、且不是登录凭据」的项。用户要求尽量声明式，因此插件、固定应用、插件挂件与锁屏布局也纳入，只有凭据与运行时路径留在状态文件里。筛法是用空的 `XDG_CONFIG_HOME`/`XDG_STATE_HOME` 跑 `noctalia config export full` 取纯默认，再与 `settings.toml` 逐键比对，按「可直接移植 / 有副作用 / 需拍板」分组后由用户决定。已固化：状态栏（半透明、方角、无端边距、接触阴影、`media` 与插件挂件 `bar_2` 在中部、内凹下角）、Dock（启用、自动隐藏、仅当前显示器、关闭占位、显示指示点、图标阴影）、热区（启用、左上角窗口切换器）、锁屏（模糊桌面、允许空密码、登录框/日历/媒体/天气/时钟五个组件的布局与 `eDP-1` 几何）、日历（启用、60 分钟刷新、事件去重、`personal_google` 账户条目）与控制中心显示事件地点、蓝牙（开启即连接、连接通知）、插件（`plugins.enabled`、`plugin_settings.*`、`widget.bar`/`bar_2`）、Shell（Sarasa UI SC、秒级时间、面板玻璃质感、遥测、半透明设置窗、屏幕圆角、启动器显示应用操作与 `pinned` 固定应用、`launch_apps_as_systemd_services`）、Umbriel 概览在启动窗口时关闭、时钟/电池/媒体/网络四个控件的偏好，以及内置模板 `btop` 与社区模板 `fcitx5`、`fzf`、`starship`。`starship` 原先误放在 `builtin_ids` 里，它不是内置模板，此前从未渲染，现已移到 `community_ids`。锁屏布局绑定笔记本的 `eDP-1`（2560x1440、scale 1.5，逻辑 1706x960），因此写在笔记本的 `desktop/noctalia/lockscreen.nix`，仅在使用 Umbriel 时启用；换显示器尺寸时应更新该主机布局。插件本身、社区模板缓存与 Google 账户的授权仍要在设置界面完成一次；在没装插件的机器上 `noctalia config validate` 会对 `widget.bar` 与 `plugin_settings` 各报一条警告，装好后消失。位置按用户选择固化为 `address = "赣州"`，坐标同步取该地址的地理编码结果作为离线兜底。
- **刻意不固化的部分：** `wallpaper.default` / `wallpaper.last` / `wallpaper.monitors.*` 是运行时状态且带 `/home/<user>` 绝对路径，由 `theme-auto.nix` 的钩子按深浅色管理；`config_version` 是状态文件版本号；`shell.app_icon_color` 与上游默认一致。`theme.templates.builtin_ids` 在界面里勾选 `kitty`、`umbriel` 会和本层的自定义模板冲突（副作用见对应章节），声明式覆盖不了界面写出的整份数组，只能在界面里取消；本机已按用户授权删掉 `settings.toml` 里的 `builtin_ids` 键，回落到声明式列表，之后若在界面再次勾选会被重新写入。`brightness.minimum_brightness` 以 1% 为目标固化为 `0.01`（滑块取 0 到 1 的小数、步进 0.01）；界面曾把下限写成 `0.99999997…`，约等于 100%，本机已按授权把状态值改为 `0.01`。
- **边界：** 固化只对**没有** `settings.toml` 的新设备生效。本机已被界面写过的键仍是界面那份赢，要改现值必须在界面里改，或删掉 `settings.toml` 里对应键；`builtin_ids` 去掉内置 `niri` 模板也要在界面里取消勾选才对本机生效（该模板的副作用见「Niri 配色改用自定义模板而非上游 `niri` 内置模板」）。
- **复查方法：** 重建后 `noctalia config validate ~/.config/noctalia/config.toml` 应为 `Config is valid`（该文件是 Home Manager 生成的只读符号链接）。要确认新设备真正拿到的值，用临时目录预演：把同一份文件复制为 `/tmp/nc/noctalia/config.toml`，再跑 `XDG_CONFIG_HOME=/tmp/nc XDG_STATE_HOME=/tmp/ns noctalia config export full`，与空配置目录下的同一命令输出逐键比对；本机的 `settings.toml` 优先级更高，直接 `noctalia config export` 看不到这里的结果。

### Noctalia 社区主题模板需要每台设备下载一次（Noctalia 层）

- **位置：** `modules/desktop/noctalia/shell.nix` 的 `theme.templates.community_ids`。
- **影响：** 社区模板不随 `noctalia` 包分发，而是设置界面从社区目录下载后缓存到 `~/.local/state/noctalia/community-templates/<id>/`（每个目录一份 `template.toml` 加 `.noctalia-cache.json`，根目录另有 `catalog.json`）。`community_ids` 只决定「缓存里哪些模板参与渲染」：二进制里对应分支是 `community template '{}' is not cached yet`，命中即跳过，声明 id 不会触发下载，`noctalia msg` 也没有按 id 预取的子命令（只有 `templates-apply`）。因此新设备上这 22 个模板在下载前是静默缺失的，表现为这些应用的配色不跟随桌面。
- **当前处理：** 仍把 id 清单声明进 `config.toml`，让设备下载完成后立刻得到同一组模板、不必逐个勾选；下载这一步无法声明式复现，需在设置界面的模板页操作一次。
- **上游：** Noctalia 5.6.0 的社区模板目录（缓存根目录的 `catalog.json` 记录来源）；上游未提供「按 id 预取」的 CLI，也没有把社区模板打进包的渠道。
- **移除条件：** 上游提供声明式安装方式（nixpkgs 打包社区模板，或 CLI 支持按 id 下载），即可改为随包装安装并把 `community_ids` 留给默认值。
- **复查方法：** 新设备进过一次设置界面的模板页后，`ls ~/.local/state/noctalia/community-templates` 应包含 `community_ids` 列出的每个 id；`noctalia msg templates-apply` 后 `journalctl --user -u noctalia | grep -i "not cached"` 应为空。

### 声明式 niri 配置里留一枚可写的 `custom.kdl`（Noctalia 层）

- **位置：** `modules/desktop/noctalia/compositor/niri/niri-config.kdl` 末尾的 `include "custom.kdl" optional=true`；模板载荷是同目录的 `niri-custom-default.kdl`，生成的输出策略由同目录的 `niri.nix` 安装为 `niri/outputs.kdl`，播种逻辑在 `home.activation.seedNiriCustomConfig`；备份往返是 `scripts/backup.sh` 的 `niri-custom-snapshot` 与 `niri-custom-apply`（脚本在 `user_profiles/mooling/niri-noctalia/`）。
- **影响：** 本层 niri 主配置和主机配置是声明式的，只读符号链接无法直接供用户临时叠加偏好（例如调整 `gaps` 或 `binds`），因此需要可写的本地出口。
- **当前处理：** `custom.kdl` 由用户手写、不归 Home Manager 管理，并以 `optional=true` 放在其余 include 之后。不同配置节的合并限制见下文。目标缺失时激活步骤优先复制旧的 `~/.config/niri-noctalia/custom.kdl`，否则播种模板；已有目标保留不覆盖，旧文件也不删除。若要恢复模板，需同时处理旧副本。构建期把模板一并放进 `niri validate` 的校验目录。
- **模板末尾那枚空 `layout` 块不可删：** NiriMod 把注释存成挂在已解析节点上的 trivia（`KdlNode.leading_trivia`），文件里一个节点都没有时没有可挂载的对象，首次保存会把整份注释连同文件一起压成单行（实测 53 行、47 条注释 → 1 行、0 条注释）。模板因此以一个空 `layout {` `}` 收尾，它解析后不含任何属性，`merge!` 只合并 `Some` 字段，而且该块来自 include（`recursion != 0`），连 `lib.rs` 里「主配置出现 `border` 且未写 `on`/`off` 时强制开边框」的分支都不会进入，所以它是惰性的。它必须放在**所有注释之后**：注释是挂到**下一个**节点的前置 trivia，锚点若放开头，其后的注释会随新节点一起被搬到文件末尾。
- **合并语义的限制（写 `custom.kdl` 前必读）：** niri 的 include 按位置原地展开、后者胜出，但各节的合并粒度并不一致。`input`、`cursor`、`layout`、`debug`、`blur`、`animations`、`gestures`、`overview` 是属性级合并，可以只写要改的项；而 `input` 下的 `touchpad`、`mouse`、`trackpoint`、`trackball` 与 `keyboard` 的 `xkb` 走的是整值替换，只写 `touchpad { tap }` 会丢掉该块其余设置。**空块同样致命：** `InputPart.touchpad` 是 `Option<Touchpad>` 且 `Touchpad` 派生 `Default`，一个没有子节点的 `touchpad` 会经 `merge_clone!` 把 tap、natural-scroll、dwt、accel-speed 等全部重置为默认值——本层早期版本正是如此（`custom.kdl` 里并排写着三个空块），已移除；`keyboard { numlock }` 因为走 `merge!` 逐属性合并，才是安全的写法。`binds` 按**按键**覆盖（删掉冲突键再新增，其余键保留，所以适合只改一两条）；`environment` 追加、同名后者胜出；`screenshot-path`、`prefer-no-csd` 取最后一次出现的值；`window-rule`、`layer-rule` 按顺序追加并叠加，但**无法取消**上游已设的属性。`output` 与 `workspace` 虽然也追加，运行时却取第一条名字匹配的块（`Outputs::find` 用 `iter().find()`），`outputs.kdl` 又排在 `host.kdl` 与 `custom.kdl` 之前，所以后续同名 `output` 块会被静默忽略。输出策略必须修改主机的 `provide.my.displayBindings` 声明。
- **透明与模糊为什么不放在 `custom.kdl`：** 背景效果描述的是这套桌面的观感而不是某台机器的偏好，所以 `prefer-no-csd`、全局 `blur true`、Noctalia 的 `layer-rule` 与概览壁纸规则都声明在 `niri-config.kdl`。全局开启不会给画不透明背景的应用（Electron、Qt）带来开销——效果画在窗口背后，不透明的窗口本来就把它盖住了；GTK 应用则由样式表提供半透明背景，因此开箱即有毛玻璃，`custom.kdl` 只在需要给个别应用关掉或微调时才写规则。这条全局规则同时给后续规则定了默认值：`blur` 与 `xray` 都经 `merge_clone_opt!` 合并，写进去只能改值、无法取消，规则又按顺序叠加且省略字段不会重置，所以 `xray false` 只在这里写一次。`xray` 的默认值容易误判：`src/render_helpers/background_effect.rs` 里只要效果可见且未显式写 `xray`，就会把它置为 `true`（省一次每帧重绘），所以「什么都不写」等于 xray 开启，采样壁纸而非背后窗口，抗锯齿圆角处会漏出壁纸色像素；要真正的毛玻璃必须显式 `xray false`。
- **应用侧透明不再用 niri 的 `opacity`：** 早期做法是在 `custom.kdl` 里给 Electron 应用写 `opacity < 1`，现在改由 GTK 样式表提供（见下条「GTK 应用的毛玻璃」）。`opacity` 的问题在 `src/layout/tile.rs`：它按 `win_alpha` 均匀淡化整个 toplevel 元素树，`border`、焦点环与阴影不参与，于是结果像素是 `0.95 × 窗口内容 + 0.05 × 模糊背景`，文字的笔画也跟着变淡——而 `xray false` 采样的是当前 framebuffer 里**已经画好**的像素，永远不会去模糊窗口自己的纹理，所以字形不可能被糊掉，只是被整体压低了对比度。GTK 样式表把 alpha 只加在窗口与标题栏的 `background-color` 上，文字与图标保持全不透明。
- **判定 `layer-rule` 是否必需看表面类型：** `window-rule` 只匹配 toplevel，layer-shell 表面（Noctalia 的 bar、dock、panel、通知、OSD）必须用 `layer-rule`。早期只写了一条全局 `window-rule { background-effect { xray false } }`，对 Noctalia 各处完全没有作用——这才是「全局 xray false 似乎不生效」的真正原因，而不是被声明式配置写死：当时声明层没有任何 `xray`、`blur`、`prefer-no-csd` 或 `layer-rule`（可查看 `niri-config.kdl` 的迁移前历史复核）。Noctalia 在 `ext-background-effects` 可用时会自行发布模糊区域，niri 对请求了区域的表面默认按 xray 处理，`layer-rule` 里的 `xray false` 只是把这一点纠正过来。
- **概览壁纸是 niri 与 Noctalia 的双侧开关：** niri 侧 `layer-rule { match namespace="^noctalia-backdrop" place-within-backdrop true }`，Noctalia 侧 `settings.backdrop.enabled = true`（上游默认 `false`）。只开一边的后果不对称：只开 Noctalia 会多出一个普通全屏 layer 表面，只写规则则匹配不到任何表面。`place_within_backdrop` 只在「规则命中 **且** 表面层级为 `Background` **且** 缓存 `exclusive_zone` 为 `DontCare`」时生效（`src/layer/mapped.rs`）。它也是唯一一个永远渲染正确的非 xray 场景：backdrop 采样的是 Noctalia 缓存好的壁纸渲染结果，而不是实时 framebuffer。Noctalia 侧键名必须用下划线（`blur_intensity`、`tint_intensity`），文档正文写的是连字符；其校验器对未知键只 `WARN` 并仍退出 0，`niri.nix` 的 `checkConfig` 因此拦不住拼写错误，只能靠人工核对。
- **启动与重载的失败行为不同：** `custom.kdl` 缺失只有一条 `WARN niri_config: optional include not found`，退出码仍为 0；文件存在却语法错误则 `niri validate` 退出码为 1，`optional=true` 挡不住解析失败。热重载遇到解析错误会保留当前配置并弹出提示，但**下次登录会退回 niri 内置默认配置**，等于丢掉整个声明层，所以这里的语法错误比缺文件严重得多。`scripts/backup.sh niri-custom-apply` 因此在覆盖前先校验：把快照放进临时目录，并与其它全部 KDL 文件（包括真实的 `config.kdl`、`outputs.kdl`、`host.kdl`、`noctalia.kdl`）一起跑 `niri validate`（用 `cp -L`，否则符号链接会让校验读到 store 里的错误路径），校验不过直接拒绝，不动现场文件。
- **上游：** niri 的 [Include 文档](https://yalter.github.io/niri/Configuration:-Include.html)（`optional=true`、位置展开、后者覆盖前者）；合并粒度与「首个 output 块生效」来自 niri-config 源码的 `merge!` / `merge_clone!` 宏与 `Outputs::find`（`niri-config/src/lib.rs`、`macros.rs`、`output.rs`）。
- **移除条件：** niri 提供官方的用户级覆盖机制（例如独立于主配置的 drop-in 目录，且各节均为属性级合并），或 Home Manager 的 niri 模块支持声明一个可写的本地覆盖文件，即可删除 include、播种激活步骤与模板副本。
- **复查方法：** `nix build .#nixosConfigurations.vmware.config.system.build.toplevel` 应通过构建期的 `niri validate` 与「两个 include 均已就位时不得出现 `optional include not found`」断言；会话内 `ls -l ~/.config/niri/custom.kdl` 应是普通可写文件（不是指向 store 的符号链接）；`niri validate -c ~/.config/niri/config.kdl` 应为 `config is valid`；改一行后可观察 `journalctl --user -u niri | grep "loaded config"` 的 500 毫秒轮询热重载是否生效。手工验证 `output` 首块生效时，在 `custom.kdl` 里加一个同名 `output` 块，`niri validate` 仍然退出 0，这正是它静默失效的证据。

### GTK 应用的毛玻璃（Noctalia 层）

- **位置：** `assets/noctalia/noctalia-glass-gtk3.css` 与 `assets/noctalia/noctalia-glass-gtk4.css`（引入语句为 `@import url("noctalia-glass.css");`）；安装逻辑是同目录 `ui.nix` 的 `home.activation.installGtkGlass`；给个别应用关掉模糊的写法在 `niri-custom-default.kdl` 的注释示例里。
- **影响：** niri 的 `background-effect` 描述的是窗口**背后**的效果，窗口自己画不透明背景时什么也看不到（niri 文档原话：窗口需要半透明才看得见背景效果），而没有任何进程能从外部改变另一个应用怎么绘制自己。GTK 应用因此必须自己画半透明背景，否则全局的 `blur true` 在它们身上毫无效果。
- **当前处理：** 用 GTK 样式表把 `window.background` 的 `background-color` 设为 `alpha(@window_bg_color, 0.85)`，并把标题栏、`.view`、`list`、`listview` 设为 `transparent`。0.85 是实测取值（像素 alpha 217），两个文件必须同步修改。`background-image: none` 不能省：adw-gtk3 的 GTK3 样式表用 `background: @headerbar_bg_color linear-gradient(...)` 画标题栏，那个不透明的 `background-image` 只有 `background-color` 是清不掉的（实测漏掉它时标题栏 alpha 停在 255）。视图层必须显式设成 `transparent` 而不是给同样的 0.85：GTK4 的窗口背景铺满整窗，两层 0.85 叠起来是 0.98，视觉上就是不透明（实测内容区曾达到 249）。
- **为什么放在独立文件而不是 `noctalia.css`：** 后者的内容是 gtk3/gtk4 两个内置模板渲染的，每次换主题或壁纸都会被重写。样式表改为从 `gtk.css` 引入，而模板的 `apply.sh` 见到 `gtk.css` 里已有 `noctalia.css` 与 `@import` 就整段跳过，因此用户追加的引入能存活。
- **为什么 `gtk.css` 不能声明式管理：** `apply.sh` 在发现目标是只读符号链接时会先 `rm` 再写成本地文件（源码注释写明是 NixOS 场景），所以把它写进 `xdg.configFile`／`home.file` 会在下一次换主题时被删掉。激活步骤只做两件事：把两份样式表复制成普通文件，以及在 `gtk.css` 里补一行引入（已有则不动，因此用户自己的顺序得以保留）。这里用 `tee` 而不是 shell 重定向，因为 `--dry-run` 只跳过命令本身，重定向会真的把文件截断。
- **两个文件都不带 `@import` 之外的 `noctalia.css` 依赖假设：** GTK3 那份以 `@import url("noctalia.css");` 开头，GTK4 那份同样如此，所以无论引入行排在 `gtk.css` 的哪一行，调色板变量都已定义。GTK 的 CSS 里**没有 app-id 选择器**（实测 GTK3 窗口 class 只有 `background`、`csd`，GTK4 相同，`Gtk.Application.get_application_id()` 不是 CSS class），所以这套样式对全部 GTK 应用生效，按应用区分只能靠 `custom.kdl` 的 `window-rule`：好在全局开启模糊后，这个限制不再意味着「要么全开要么全关」，需要例外时写一条 `blur false` 即可。
- **上游：** niri 的 [Window Effects 文档](https://yalter.github.io/niri/Configuration:-Window-Effects.html)（`blur` 说明为「在窗口背后启用模糊」，并给出窗口需半透明的前提）；GTK 的 [CSS 总览](https://docs.gtk.org/gtk4/css-overview.html) 与 `alpha()` 函数。GTK3 圆角与不透明区域的既有问题记录在 niri 的 `docs/wiki/Application-Issues.md`。
- **移除条件：** GTK 或主题提供声明式的窗口透明度开关（例如 libadwaita 暴露透明度变量），或 niri 支持模糊窗口自身的像素、从而不再需要应用侧配合。
- **复查方法：** 重建后 `ls -l ~/.config/gtk-{3,4}.0/gtk.css ~/.config/gtk-{3,4}.0/noctalia-glass.css` 应都是普通文件（不是 store 符号链接），且 `gtk.css` 里有且只有一行 `noctalia-glass.css` 引入；重复激活不应追加第二行。**验收必须看像素 alpha，不能用 GTK 的不透明区域报告**：表面任何一处透明后 GTK 就不再上报不透明区域，因此在标题栏仍不透明、内容区叠到 249 时该信号依然「通过」。可用 `GTK_THEME=adw-gtk3` 启动一个 scratch `XDG_CONFIG_HOME` 下的最小窗口取样，标题栏、内容区、列表三处应同为 217（对照组的 255 表示样式未生效）。

### NiriMod 的 `nirimod` 命令默认指向可写的 `custom.kdl`（Noctalia 层）

- **位置：** `modules/desktop/noctalia/compositor/niri/packages.nix` 里的 `nirimodCustom`（对 `pkgs.nirimod` 做 `overrideAttrs`，追加 `makeWrapperArgs`）；上游包在锁定 nixpkgs 的 `pkgs/by-name/ni/nirimod/package.nix`，版本 `0-unstable-2026-09-19`。
- **影响：** Noctalia 没有窗口规则的图形编辑器，上游也明确不做。`noctalia-dev/noctalia` 的功能请求 [#4268](https://github.com/noctalia-dev/noctalia/issues/4268)（为合成器配置文件加一个设置页）已被关闭为 `NOT_PLANNED`，理由是同时支持七种以上合成器配置文件的成本过高，维护者给出的替代方案正是 Niri 用 NiriMod。Noctalia 的插件市场目前也没有等价插件（仅「社区插件即将推出」），`noctalia --help` 的子命令只有 `completions`、`config`、`dmenu`、`firefox-theme`、`msg`、`plugins`、`theme`。
- **当前处理：** 装 NiriMod，但让 `nirimod` 命令本身默认打开 `~/.config/niri/custom.kdl`。做法是覆盖 `makeWrapperArgs` 注入 `--add-flags "--config=..."`，不动上游的 `preFixup`（它负责把 `gappsWrapperArgs` 追加进 `makeWrapperArgs`，覆盖属性时用 `(old.makeWrapperArgs or []) ++ [...]` 即可保留）。上游 `bin/nirimod` 是 `makeWrapper` 产物，真实入口是 `bin/.nirimod-wrapped`；桌面项 `io.github.nirimod.desktop` 的 `Exec=nirimod`，所以图形启动与命令行走同一份包装脚本。
- **为什么指向单文件后是安全的：** 传入 `--config` 后 `kdl_parser.set_paths()` 把 `NIRI_CONFIG` 设为该文件、`_config_dir` 设为其父目录，由于该文件没有 include，`is_multi_file` 为假，保存走 `save_niri_config()` 单文件分支，只写 `custom.kdl`。多文件分支则会重写 include 指向的每个文件，其中 `config.kdl`、`host.kdl` 都是 store 里的只读符号链接，实测报 `OSError: [Errno 30] Read-only file system`，而且 `custom.kdl` 在失败前已被写大，没有回滚。
- **两个必须记住的传参事实：** 其一，`makeWrapper` 把每个 `--add-flags` 的值**原样**交给程序，用 `lib.escapeShellArg` 包一层会送出字面引号，`strace` 实测 argv 为 `['--config=...']`（含引号），GLib 只把带引号的那项当位置参数丢掉，注入静默失效。其二，`--add-flags` 的值按空白拆分成多个参数，路径含空格会碎成两段，主目录不含空格时默认的 `$HOME/.config` 不受影响；要兼容带空格的路径只能改用 `--add-flags` 之外的机制（例如自定义 `postFixup` 手写包装脚本）。
- **覆盖顺序：** 注入的 `--config` 排在用户参数之前，而 GLib 对重复出现的同名选项取**最后一个**，因此 `nirimod -c other.kdl` 仍能临时改目标。GUI 里持久化的 `config_path` 设置优先级低于命令行，包装注入的这一项始终生效。
- **上游：** [srinivasr/nirimod](https://github.com/srinivasr/nirimod)（MIT，GTK4/libadwaita）；窗口规则页面在 `nirimod/pages/window_rules.py`（Add Window Rule / Add Layer Rule）。相邻替代：`xoalt/mangomod`（面向 mangowc）、`enricolo4/niri-config-gui`，功能均不及 NiriMod。
- **移除条件：** Noctalia 提供内置的窗口规则编辑器（或插件市场出现等价插件），即可删掉这个覆盖；届时应优先用上游图形编辑器写同一份 `custom.kdl`。
- **复查方法：** `nix build .#nixosConfigurations.vmware.config.system.build.toplevel` 后 `strace -f -e trace=execve -s 400 "$(command -v nirimod)" --help 2>&1 | grep nirimod-wrapped`，参数列表应含 `--config=/home/<user>/.config/niri/custom.kdl` 且**不含**引号；`nirimod --version` 应为 `NiriMod 0.5.0`。图形侧保存后跑 `./scripts/backup.sh niri-custom-snapshot mooling` 再 `git diff`，应只出现新增的节点而注释仍在；`ls -l ~/.config/niri/config.kdl` 应仍是 store 符号链接、内容未被改写。

### 上游二进制缓存

- **Umbriel：** `modules/desktop/noctalia/input.nix` 跟踪[缓存构建成功后才更新的分支](https://github.com/noctalia-dev/umbriel/blob/cachix/docs/user/installation.md#binary-cache)。会话仍由 Nixpkgs 的 NixOS 模块管理。`modules/desktop/noctalia/compositor/umbriel/system.nix` 默认选择上游合成器和配套门户，仅在使用该合成器时添加 `noctalia.cachix.org` 及其公钥。需要补丁的笔记本仍使用基于 Nixpkgs 的两个包。
- **DeepSeek Harness：** `apps/deepseek-harness/input.nix` 与 `modules/system/nix.nix` 为 Git 版 CLI 和桌面版使用 `mooling.cachix.org` 的[发布缓存](https://github.com/Mooling0602/deepseek-harness-linux/blob/0.4.1-alpha.1-1/package/nix/README_zh_CN.md#可选的二进制缓存)。每种架构仅最近一次成功固定的版本保证不被回收。更新锁定版本后，部署前应确认发布包已缓存。
- **Axolotl Launcher：** [官方 flake](https://github.com/Axolotl-Launcher/Axolotl/blob/v1.11.6/flake.nix) 需要子模块，且缓存可能落后于 `main`，因此 `apps/axolotl-launcher/input.nix` 使用 Git 发行标签。图形主机通过 `modules/system/nix.nix` 启用 `axlmc.cachix.org` 及其公钥。更换标签前，先在[官方缓存清单](https://github.com/Axolotl-Launcher/Axolotl-Cachix#readme)核对发行提交和目标架构。重新生成两个入口并分别检查锁文件。以笔记本为例，用 `nix path-info --store https://axlmc.cachix.org --sigs "$(nix eval --raw .#nixosConfigurations.mooling-laptop.pkgs.axolotl-launcher.outPath)"` 检查签名。
- **原因：** 保留各输入自己锁定的 Nixpkgs。即使版本号相同，跟随系统 Nixpkgs 也可能改变 Store 路径。独立锁定可能需要额外下载运行时依赖。启用缓存的主机在整个 Nix 守护进程范围内信任相应公钥，并非仅对上述包生效。
- **移除条件：** 缓存停用或不再可信时，同时删除其地址和公钥。Umbriel 可移除输入及包默认值，恢复 Nixpkgs 二进制包。DeepSeek Harness 不再需要匹配发布缓存时，可重新评估是否跟随系统 Nixpkgs。
- **复查方法：** 在使用上游 Umbriel 的主机上，用 `programs.umbriel.package` 和 `portalPackage` 求值所得输出路径执行 `nix path-info --store https://noctalia.cachix.org --sigs <compositor-path> <portal-path>`。对 DeepSeek Harness，用主机的包输出路径执行 `nix path-info --store https://mooling.cachix.org --sigs <dsh-path> <dsh-desktop-path>`。检查各自的 Cachix 签名。

### mooling-laptop 上 Umbriel 使用 NVIDIA 渲染的 CPU copy 补丁

- **位置：** `hosts/mooling-laptop/desktop/noctalia/umbriel/gpu.nix` 仅为笔记本的 Umbriel 所依赖的 wlroots 应用 `patches/wlroots-0.20-mgpu-cpu-copy.patch`。两种 GPU 模式共用该包，但只有 NVIDIA 模式设置 `WLR_DRM_MGPU_CPU_COPY=1`。其他主机使用未打补丁的上游 Umbriel 校验配置并启动会话。
- **范围检查：** 运行 `nix eval --offline --impure --json --expr 'let flake = builtins.getFlake (toString ./.); in map (test: import test { inherit flake; }) [ ./tests/laptop-compositor-gpu-eval.nix ./tests/noctalia-eval.nix ]'`。
- **原因：** 内屏 `eDP-1` 接在 Intel 卡上。实测 NVIDIA 无法导入 Intel 的 dma-buf，Intel 也无法导入 NVIDIA 的 tiled dma-buf，NVIDIA GBM 又拒绝分配 LINEAR，所以两个方向都没有零拷贝路径。niri 能用 NVIDIA 渲染，是 Smithay 的 `MultiRenderer` 在找不到共同 modifier 时回退到 CPU copy，不是直接跨 GPU 扫描。
- **补丁内容：** wlroots 0.20.2 的 `wlr_allocator_autocreate` 在开关打开时优先用渲染器的 DRM fd 分配输出缓冲；主 DRM backend 也初始化 mgpu renderer，并额外用 `WLR_RENDER_DRM_DEVICE` 建一个 NVIDIA readback renderer；CPU copy 模式下输出格式集合改用 readback renderer 的 render formats，`drm_surface_blit` 不再尝试让扫描 GPU 导入源缓冲，而是直接用 readback renderer 以 `DRM_FORMAT_ARGB8888` 读回，再用扫描 GPU 的 renderer 上传并 blit；`drm_connector_prepare` 在 CPU copy 模式下跳过扫描 GPU 的 modifier 检查。每个输出缓存 CPU 像素及上传纹理，在损伤信息可靠时只读回和上传损伤矩形，再将完整纹理绘制到轮换的目标缓冲。首次复制、损伤不可用、裁剪缩放、提交失败或重新配置后退回整帧；矩形超过 3 个或损伤面积达到 75% 时也退回整帧。光标仍整帧复制。
- **代价：** 全屏更新时 2560x1440 每帧约 14.7 MB，60 Hz 约 0.9 GB/s 读加写，165 Hz 约 2.4 GB/s 读加 2.4 GB/s 写；局部更新可降低跨卡读回与上传，但最终目标缓冲仍整帧绘制。读回仍同步发生在合成器提交路径，wlroots GLES2 的读回包含 `glFinish`，可能增加延迟；ARGB8888 路径也会将高于 8 位的色深降到 8 位。这次优化已在实际设备上使用，面积阈值仍只是启发式；若高刷新率或重负载下仍卡顿，优先降到 60 Hz 或减少模糊，异步 PBO 则需要另行设计同步与帧延迟。
- **同步边界：** 输出状态提供显式 wait timeline 时先等待该同步点；未提供时依赖 DMA-BUF 隐式同步。读回 context 的 `glFinish` 不能代替对另一个 context 的生产者同步，不能据此保证所有驱动组合正确，需在实际设备上观察撕裂和半帧。GLES2 会按 `wlr_buffer` 缓存 EGLImage 和 FBO，但每次仍创建纹理包装，并可能重新绑定图像。
- **开关与回退：** 普通启动项选择 Intel 且不设置 `WLR_DRM_MGPU_CPU_COPY`；`noctalia-nvidia` 特化选择 NVIDIA 并启用该变量。单独将该变量设为 `0` 不会将渲染器切出 NVIDIA。开启 CPU copy 时，如果未指定渲染节点或渲染节点与主扫描设备属于同一物理 GPU，主 DRM backend 跳过 CPU copy，并以 ERROR 级别记录原因；分配器也按物理设备比较而不是比较 fd 数字，同卡保留 backend fd。节点无效或无法辨认设备则报错，不猜测设备关系。黑屏时切 `getty@tty2` 或启动旧世代。
- **验证：** 新版补丁已构建通过 wlroots、Umbriel 与 `mooling-laptop` 系统闭包；Umbriel 构建测试 91 项通过、71 项跳过。该补丁已在实际双显卡设备上稳定使用了一段时间；曾在一次游戏直播时发生系统卡死，但尚未确认与此补丁有关。旧版已在 generation 38 登录成功，`nvidia-smi` 的进程列表能看到 `umbriel` 使用 NVIDIA 显存；`systemctl --user show umbriel.service -p Environment` 在 `noctalia-nvidia` 特化中应含两个变量，在普通启动项中只应包含 Intel 渲染设备；日志不应再出现 `Failed to pick primary buffer format`、`Unsupported CPU copy read format` 或每帧重复的 `eglCreateImageKHR` 错误。若黑屏，优先看 `Failed to import source buffer into CPU copy renderer`、`Failed to read pixels`、`Failed to upload CPU copy buffer` 或 `Failed to prepare source buffer for multi-GPU blit`。
- **录屏边界：** 即使合成移到 NVIDIA，`gpu-screen-recorder` 仍按 eDP-1 连接的 Intel 做 KMS 捕获和 VAAPI 编码，不会自动改用 NVENC；要 NVENC 仍应使用 OBS 加 PipeWire 屏幕捕获。此补丁只改善合成路径。
- **上游：** wlroots 的 multi-GPU 复制路径见 MR [!4556](https://gitlab.freedesktop.org/wlroots/wlroots/-/merge_requests/4556) 与 [!4055](https://gitlab.freedesktop.org/wlroots/wlroots/-/merge_requests/4055)；两者仍未合并，且假设 dma-buf 可跨 GPU 导入。NVIDIA 的 dma-buf 限制见 [open-gpu-kernel-modules#243](https://github.com/NVIDIA/open-gpu-kernel-modules/discussions/243)。
- **移除条件：** wlroots 上游实现可用的跨 GPU CPU copy、NVIDIA 驱动支持导入 Intel dma-buf，或笔记本不再使用 Umbriel 时，删除补丁、笔记本配置中的包覆盖和 CPU copy 开关。同步调整范围测试，若仍需选择渲染设备则保留相应配置。

### Umbriel 配色改用自定义模板而非官方内置模板（Noctalia 层）

- **位置：** `modules/desktop/noctalia/compositor/umbriel/home.nix` 的 `user.umbriel-colors`；载荷是同目录的 `umbriel-palette.toml`，输出 `~/.config/umbriel/noctalia.toml`；`umbriel-config.toml` 以 `[include.optional]` 引入它。
- **影响：** Noctalia 5.6.0 自带的 `umbriel` 内置模板除了渲染 `noctalia.toml`，其 `apply.sh` 还会就地改写 `~/.config/umbriel/config.toml` 追加 include。本层的 `config.toml` 由 Home Manager 写成只读 store 符号链接，改写要么失败，要么把声明式文件替换成本地副本。
- **当前处理：** 只复用模板载荷的渲染，`builtin_ids` 不列 `umbriel`；`user.umbriel-colors` 没有 `post_hook`，只写独立文件，include 由声明式配置自己声明。
- **上游：** `noctalia/assets/templates/umbriel/apply.sh`；模板文档 <https://docs.noctalia.dev/noctalia/templates/official/umbriel/>。
- **移除条件：** 上游 `apply.sh` 改为只写独立文件，或 Home Manager 模块允许把 include 声明进 `settings`。
- **复查方法：** 会话内 `ls -l ~/.config/umbriel/config.toml` 仍应是指向 store 的符号链接，`~/.config/umbriel/noctalia.toml` 应存在且含 `[colors]`；`umbriel config validate` 通过。

### Umbriel 层改用 greetd 的 noctalia-greeter

- **位置：** `modules/desktop/noctalia/login-manager/default.nix`；通过 `my.loginManager` 选择，未选中 dux 时不为了登录器启用 niri。
- **原因：** Noctalia Greeter 自带 wlroots 合成器，独立于用户会话。Dux 要求 `programs.niri.enable`，而 Nixpkgs 的 `nixos/modules/programs/wayland/niri.nix` 还会注册 Niri 登录入口。因此仅在 Dux 且用户只选 Umbriel 时将 `sessionPackages` 限为 Umbriel。Dux 能够在不注册 Niri 会话的情况下运行后，移除此例外，并用 `tests/noctalia-eval.nix` 的 `umbriel-dux` 用例复查。
- **与 VMware 的区别：** 「登录器不能用 noctalia-greeter」一节记录的是 vmwgfx 上的 dmabuf 问题；本机 eDP 由 i915 驱动，不是同一条渲染路径。构建期只能确认 greetd 命令、`greeter.toml` 与同步规则正确，实际画面仍需重启后确认。
- **外观：** `login-manager/default.nix` 打开 `shell.greeter_sync.auto_sync`，Noctalia 把壁纸、调色板、深浅模式、圆角缩放、Shell 字体与显示器布局写入 `/var/lib/noctalia-greeter/sync.toml`；`passwordlessSyncUsers` 让当前用户免密调用受约束的同步助手，助手不接受会话命令。`greeter.toml` 的声明值优先于同步值，所以本层只声明键盘与光标，不写壁纸和调色板；首次登录前同步文件不存在，登录界面使用 greeter 自带默认外观，登录后自动补齐。
- **逃生通道：** `getty@tty2` 与 dux 层相同，tty1 归 greetd；模板实例单元必须同时声明 `wantedBy = [ "getty.target" ]`。
- **回退：** 登录界面不可用时 Ctrl+Alt+F2 进 tty2；把主机的 `my.loginManager` 改为 `"dux-greeter"`，或回退到上一个系统世代。
- **上游：** [noctalia-greeter](https://github.com/noctalia-dev/noctalia-greeter) 1.7.1；nixpkgs 模块 `services.displayManager.noctalia-greeter`；greetd 的 `greeter` 用户由 greetd 模块创建。
- **复查方法：** `journalctl -b -u greetd` 不应出现 `greeter exited without creating a session`；`systemctl is-active getty@tty2` 为 active；登录后 `/var/lib/noctalia-greeter/sync.toml` 应存在；`noctalia msg greeter-sync` 手动同步应成功。

### Umbriel 用 autostart 合入 `~/.Xresources`

- **位置：** `modules/home/defaults/theme.nix` 的 `Xft.dpi`；`modules/desktop/noctalia/compositor/umbriel/umbriel-config.toml` 的 `general.autostart`。
- **影响：** X11 应用不会自己读取 `~/.Xresources`。WPS 等只读 `Xft.dpi` 的 X11 程序在原生分辨率下如果拿不到 1.5 的 DPI，界面会按 96 DPI 显示而偏小。`xwayland_xsettings` 覆盖不到这些程序。
- **当前处理：** 当前 Umbriel 在运行 autostart 前已经创建 Xwayland 的 display socket，因此用 `xrdb -merge` 在会话启动时合入；命令带 `until` 重试，避免 X server 尚未接受连接。`xwayland_xsettings` 继续负责读取 XSETTINGS 的程序。
- **上游：** Umbriel 配置文档的 General 与 Xwayland 两节，<https://github.com/noctalia-dev/umbriel/blob/main/docs/user/configuration.md>。
- **移除条件：** Umbriel 或 Xwayland 自己在启动时加载 X resources，或相关 X11 程序改用 XSETTINGS。
- **复查方法：** 登录后 `xrdb -query | grep Xft.dpi` 应输出 `Xft.dpi: 144`；`journalctl --user -u umbriel -b | grep xrdb` 应能看到启动记录；WPS 等 X11 程序的字号应与 1.5 缩放匹配。

### Xwayland 下的 X11 应用按原生分辨率渲染

- **位置：** `modules/desktop/noctalia/compositor/umbriel/umbriel-config.toml` 的 `general.xwayland_native_resolution`。
- **原因：** X11 没有分数缩放。Umbriel 默认让 X11 应用看到 1706x960 的逻辑分辨率，再由合成器放大 1.5 倍。Wine prefix 的 `LogPixels` 是 144，本身已按 150% 绘制，两者叠加成 2.25 倍，文字明显发虚。开启后 X11 看到 2560x1440，Wine 的 144 DPI 与原生物理像素一一对应，窗口清晰。
- **当前处理：** 设为 `true`，并保留默认的 `xwayland_xsettings = true`，由 XSETTINGS 向 GTK、Chromium、Electron、Steam 等公布 1.5 的界面缩放。不读取 XSETTINGS 的旧 X11 程序界面会显小，这是该取舍的已知代价。
- **上游：** Umbriel 配置文档的 Xwayland 一节，<https://github.com/noctalia-dev/umbriel/blob/main/docs/user/configuration.md>。
- **移除条件：** Xwayland 支持按输出分数缩放，或相关 X11 应用全部改用原生 Wayland、不再需要全局原生分辨率。
- **复查方法：** 重登后 `xdpyinfo` 应显示 `2560x1440`，分辨率约为 144 DPI；`umbriel config get general.xwayland_native_resolution` 输出 `true`；Wine 窗口应清晰且大小正常，`WINEPREFIX=~/.wine wine reg query 'HKCU\\Control Panel\\Desktop' /v LogPixels` 仍为 `0x90`。

### Wine 的 PipeWire 与 WoW64 兼容层

- **位置：** `modules/system/packages.nix` 的 `pulseaudio`；`modules/optional/wine.nix` 的 `wine64-symlink`、`WINEDLLOVERRIDES`、`QT_PLUGIN_PATH`，以及由 `my.wine.enableFishOverrides` 控制的 Fish 配置。
- **影响：** 禁用 `winealsa.drv`，改由 PipeWire 的 PulseAudio 兼容层处理音频，以避免 `winecfg` 枚举音频设备时卡死；同时伪造 `wine64`，满足 WoW64 模式下的 `winetricks` 查找。
- **相关提交：** `89f35ae`（`fix: add pulseaudio and disable winealsa to prevent winecfg audio tab freeze`）；`6201ec7`（`fix: add wine64 symlink for winetricks WoW64 compatibility`）。
- **移除条件：** 当前 Wine 在 PipeWire 下运行 `winecfg` 不再卡死，且 WoW64 的 `winetricks` 可直接找到实际的 `wine64` 可执行文件。
- **复查方法：** 在测试环境中移除上述覆盖，运行 `winecfg` 并执行实际使用的 WoW64 `winetricks` 流程；两者通过后再删除兼容层。

### Wine 应用的托盘图标经 XEmbed 桥接进入系统托盘

- **位置：** `modules/optional/xembed-sni-proxy.nix`（由 DMS 与 Noctalia 桌面层导入）。
- **影响：** Niri 不提供 XEmbed 托盘宿主。无人认领 `_NET_SYSTEM_TRAY_S0` 时，Wine 托盘图标可能变成独立的 Xwayland 浮动窗口。`xembedsniproxy` 认领该选择，并把图标转换成 Noctalia 或 DMS 能显示的 StatusNotifierItem。`snixembed` 的桥接方向相反。
- **构建范围：** `modules/optional/xembed-sni-proxy/package.nix` 只从 `kdePackages.plasma-workspace` 取源码和版本。相邻的 `CMakeLists.txt` 构建[上游代理目标](https://invent.kde.org/plasma/plasma-workspace/-/blob/v6.8.4/xembed-sni-proxy/CMakeLists.txt)，只安装可执行文件，由 Home Manager 负责启动。如果给整个工作区打补丁，即使只需要 Dolphin 的应用菜单，也无法复用原版工作区的二进制缓存。
- **相关提交：** `e5462e1`（`feat(tray): bridge XEmbed tray icons into the StatusNotifierItem tray`）。
- **已知取舍：** XEmbed 图标是小位图，保持原始 22 到 24 像素尺寸，在 HiDPI 输出上偏软；应用托盘的右键菜单仍是 Xwayland 窗口，niri 会把它当作普通窗口显示在指针附近，而不是弹出菜单。代理启动前已在运行的应用需要重启，图标才会移入托盘。
- **黑块问题：** `xembedsniproxy` 为每个图标映射一个 32×32 的 override-redirect X11 容器。Umbriel 对这类未管理的 XWayland 窗口忽略 `_NET_WM_WINDOW_OPACITY=0`，黑块可能遮住 Noctalia 栏。只有独立代理应用 `patches/plasma-workspace-xembed-sni-proxy-bounding-shape.patch`。补丁清空容器的 bounding shape，保留窗口映射，供 Composite 离屏读取，同时保留点击处理。
- **上游：** <https://invent.kde.org/plasma/plasma-workspace/-/blob/master/xembed-sni-proxy/sniproxy.cpp>。上游仍使用 `_NET_WM_WINDOW_OPACITY`，未针对未管理 override-redirect 窗口提供 bounding shape 规避。
- **移除条件：** 上游修复黑块或所有目标合成器都正确处理透明度属性后，改用原版代理并移除本地构建。如果 Nixpkgs 先提供独立代理包，则只给该包打补丁。不再有 X11 或 Wine 应用需要桥接时，移除该服务。
- **复查方法：** 重建后 `systemctl --user status xembed-sni-proxy` 应为 active；运行一个带托盘图标的 Wine 应用，`busctl --user get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems` 应出现对应项，图标显示在 Noctalia 栏的托盘里，屏幕上不再出现独立黑块。对 `xembedsniproxy` 的容器窗口执行 `xwininfo -shape -id <id>`，bounding shape extents 应为 `0x0+0+0`；点击托盘图标后菜单或主窗口仍应正常打开。

### Apollo 串流模块被永久移除

所有串流相关的 flake 输入、模块代码均已被删除，用户不再使用。

相关提交： `bd9bd97`（`fix!: remove apollo/sunshine streaming service completely`）

### DMS 日照计划缺少坐标

- **位置：** `modules/desktop/dms/theme.nix` 及同目录下的 `fill-solar-location.py`。
- **原因：** [会话默认值](https://github.com/AvengeMedia/DankMaterialShell/blob/b1417deaa3d303080c80a9be1f39454df5d152ba/quickshell/Common/settings/SessionSpec.js#L153-L170)中的经纬度为零。[ThemeAutoService](https://github.com/AvengeMedia/DankMaterialShell/blob/b1417deaa3d303080c80a9be1f39454df5d152ba/quickshell/Services/ThemeAutoService.qml#L298-L336) 仅在两者都非零时发送手动位置。这些字段属于可写会话，不属于主设置。夜间色温计划共用坐标，但本修复不会打开夜间色温调节。
- **范围：** 为新会话初始化位置。旧会话只有在已开启按位置切换、未用 IP 定位、两个坐标都缺失时才补齐。不覆盖手动位置、仅填一项的坐标、定时计划或关闭的计划。主机位置后续变化不会替换会话已有位置。
- **移除与验证：** 不再存在缺位置的计划，或上游支持在保留可写会话的同时声明主机默认位置后，可移除修补步骤。运行 `nix build --offline --no-link --impure --file tests/dms-solar.nix`。

### DMS 与 Noctalia 切换时的 Qt6 配置

- **位置：** 两个桌面的界面模块共同导入 `modules/desktop/qt6ct-handoff.nix`。
- **原因：** DMS 在可写文件中[写入图标主题](https://github.com/AvengeMedia/DankMaterialShell/blob/b1417deaa3d303080c80a9be1f39454df5d152ba/quickshell/Common/SettingsData.qml#L2044-L2072)并[修改 Qt 配色](https://github.com/AvengeMedia/DankMaterialShell/blob/b1417deaa3d303080c80a9be1f39454df5d152ba/quickshell/scripts/qt.sh#L21-L65)。切回 Noctalia 时，如果该文件与 `.backup` 同时存在，Home Manager 的整个激活过程会在 `checkLinkTargets` 中止。
- **例外：** 仅对声明式的 `qt6ct/qt6ct.conf` 启用 `force`，跳过固定后缀检查。在 `writeBoundary` 之后、`linkGeneration` 之前将普通文件保存到 `qt6ct.conf.writable`，如有旧的普通副本则编号保留。遇到非预期链接或特殊文件时拒绝替换。DMS 在 `linkGeneration` 之后仅当目标不存在时还原可写文件。全局备份保护保持启用。旧代次没有这套交接逻辑。
- **首次使用：** [Matugen 刷新 Qt 的逻辑](https://github.com/AvengeMedia/DankMaterialShell/blob/b1417deaa3d303080c80a9be1f39454df5d152ba/core/internal/matugen/matugen.go#L1837-L1843)只更新时间戳，不会创建文件。仅当两个路径均不存在时，DMS 激活步骤才复制一份可写配置，设置 `custom_palette=true` 和 `DankMatugen.colors` 路径，不指定图标主题。若 DMS 能在刷新 Qt 前可靠地初始化文件，即可移除这一步。
- **移除条件：** 两个桌面可以采用相同的文件管理方式，既不会替换声明式链接，也不影响 DMS 更新图标与配色。更换 Home Manager 文件激活器前需要重新验证激活顺序。
- **验证：** `nix build --offline --no-link --impure --file tests/qt6ct-handoff.nix` 在临时家目录中运行锁定版本的 Home Manager 文件操作和 DMS Qt 脚本。

### Home Manager 冲突备份后缀

- **位置：** `modules/core.nix` 的 `home-manager.backupFileExtension = "backup"`。
- **影响：** 激活时会将与 Home Manager 目标文件冲突的既有文件重命名为 `.backup`；原用于处理由 DMS/Niri 运行时管理的 `config.kdl` 冲突。
- **DMS 迁移：** Home Manager 现已管理 Niri 入口文件和 DMS 的 `settings.json`，不接管会话状态。DMS 不再启用 `home.overwriteBackup`。如果冲突的普通文件和它的 `.backup` 同时存在，激活前应将两者另行保存。旧的 `config.d/00-nixos.json` 需要单独检查，因为 [DMS 会在主设置之后加载分片](https://github.com/duxlabs-dev/dux-docs/blob/f26ac7bb4cfb1b842ad6b89704d3f7dcf2d40f68/docs/dms/managing.mdx#L248-L254)。
- **移除条件：** 不存在其他需要保留的 Home Manager 目标文件冲突，且移除该选项后的 Home Manager 激活成功。
- **复查方法：** 临时移除该选项后执行常规 `nixos-rebuild switch`；若激活报出文件冲突，先确认该目标文件是否应由 Home Manager 接管，再决定是否保留该后缀。

### 登录器不能用 noctalia-greeter（VMware 的 vmwgfx 处理不了 dmabuf 缓冲）

- **位置：** `modules/desktop/noctalia/login-manager/dux-greeter/default.nix`：选用 nixpkgs 自带的 `services.displayManager.dux-greeter`（`compositor.name = "niri"`），并用 `configHome` 复用 `~/.config/DankMaterialShell` 里既有的外观；同文件另启用 `getty@tty2` 作为逃生通道。
- **影响：** noctalia-greeter 自带 `noctalia-greeter-compositor`（wlroots 0.20.2）。在 VMware 的 vmwgfx + SVGA3D 上它无法妥善处理 greeter 客户端交来的 dmabuf 缓冲：`close_all_bo_handles()`（`backend/drm/fb.c:107`）对 GBM 已关闭的 GEM handle 再关一次，vmwgfx 返回 `EINVAL`（日志为 `drmCloseBufferHandle failed: Invalid argument` 与 `[types/wlr_linux_dmabuf_v1.c:223] Failed to close buffer handle for plane 0`），随后合成器主动向客户端报协议错误（greeter 侧 `Wayland dispatch_pending failed: protocol error 7`），greeter 退出，greetd 报 `greeter exited without creating a session` 且**不重试**，表现为开机日志滚完后黑屏。
- **两次绕过均失败（记录以免重走）：** 第一版导出 `WLR_SCENE_DISABLE_DIRECT_SCANOUT`、`WLR_DRM_NO_MODIFIERS`、`WLR_NO_HARDWARE_CURSORS`（三个名字逐个核对存在于 `libwlroots-0.20.2`），它们碰不到客户端缓冲导入，仍复现；第二版让两侧都离开 dmabuf（合成器 `WLR_RENDERER=pixman`、客户端 `LIBGL_ALWAYS_SOFTWARE=1`），同样复现。因此不再在该合成器上尝试。
- **当前处理：** 改用 `dux-greeter`。它把界面跑在 **niri** 里，而 niri 基于 smithay 而非 wlroots，在这台 GPU 上正常（世代 27 的 DMS 会话即为长期证据）；`configHome` 指向用户家目录后，登录界面直接读现有的 `~/.config/DankMaterialShell/settings.json`、`~/.local/state/DankMaterialShell/session.json` 与 `~/.cache/DankMaterialShell/dms-colors.json`，外观与既有配置一致。Noctalia 会话本身不受影响。该限制只针对 VMware 主机；mooling-laptop 的 Umbriel 层已切到 noctalia-greeter，见上一节。
- **逃生通道：** 默认只在 tty1 起 getty，而 tty1 归 greetd，登录界面出问题时没有控制台可登录，因此启用 `getty@tty2`。注意**仅设 `enable = true` 不够**：NixOS 生成的模板实例单元没有 `[Install]` 段，`getty.target.wants/` 下不会出现链接，systemd 从不启动它（世代 29 实测如此）；必须同时声明 `wantedBy = [ "getty.target" ]`（世代 30 起已在 etc 中确认链接存在）。
- **上游：** [noctalia-greeter](https://github.com/noctalia-dev/noctalia-greeter)（自带合成器 1.6.0）、wlroots 0.20.2、Mesa 的 `drmCloseBufferHandle`（[wlroots#3234](https://github.com/swaywm/wlroots/issues/3234) 即引入该调用的改动）。上游未见 VMware 报告，同类症状只有 [#149](https://github.com/noctalia-dev/noctalia-greeter/issues/149)。
- **移除条件：** noctalia-greeter 或 wlroots 能在 vmwgfx 上正常导入客户端缓冲（启动日志不再出现上述两条错误且登录界面可用），即可改回 `services.displayManager.noctalia-greeter` 并删掉本层的 dux-greeter 接线；届时若已不需要 DMS 生态，它亦可一并移除。`getty@tty2` 可在登录界面不再脆弱后移除。
- **复查方法：** 重启后确认登录界面出现，`journalctl -b | grep -E "dms-greeter|greeter exited"` 无异常，`systemctl is-active getty@tty2` 为 active。仍黑屏时 Ctrl+Alt+F2 登录 tty2，跑 `~/check.sh`，或直接 `niri-session` 进入桌面。

### 登录界面的调色板与控件由 greeter-appearance.nix 提供

- **位置：** `modules/desktop/noctalia/login-manager/dux-greeter/greeter-appearance.nix`：`colors.json` 调色板、`settings.json` 控件表、`/var/lib/dms-greeter/users/<user>/profile.jpg` 图标，以及 `greetd-sync-mode` 单元。
- **适用范围：** 选择 `dux-greeter` 时生效，与会话合成器无关；Noctalia Greeter 使用上一节的 greeter sync。
- **影响：** dux-greeter 读的是登录瞬间的快照。`/var/lib/dms-greeter/` 下的 `colors.json`、`session.json`、`settings.json` 都由 greetd 的 `preStart` 从用户家目录拷来（`~/.cache/DankMaterialShell/dms-colors.json`、`~/.local/state/DankMaterialShell/session.json`，以及 `configHome` 下同样位置的 DMS 文件）。没有这些文件时登录器用自己的默认值：没有壁纸、没有电源按钮、配色是 M3 基线紫。
- **调色板的来源：** 原先用 matugen 从两张壁纸各生成一半，而 matugen 与 Noctalia 是两套 Material 3 实现，对浅色壁纸挑了不同色簇：`--prefer darkness` 恰好复现了 Noctalia 的深色结果（`#bcc2ff`），浅色却给出 `#006a65`，桌面渲染的是 `#276561`，登录界面的强调色因此明显不同。现在改用 `noctalia theme <壁纸> --scheme <theme.wallpaper_scheme> --light|--dark`，与桌面同一实现，数值一致（浅色 `primary #276561`、`background #f8faf8`）；Noctalia 输出的 74 个角色覆盖了登录器读的 30 个，所以不再挑角色。
- **必须声明 `currentThemeName = "dynamic"`：** 登录器只在主题为 `dynamic` 时加载 `colors.json`（`quickshell/Common/Theme.qml` 的 `applyGreeterTheme()` 在 `themeName !== dynamic` 时直接返回），而 `dux-qml-common` 的 `SharedSettingsSpec.js` 把该键默认成 `"purple"`。只放调色板文件而不声明这个键，登录界面会一直用 M3 基线紫（`#6750A4` / `#D0BCFF`），看上去像「调色板没有生效」。
- **生效时机：** `preStart` 只在 greetd 服务启动时执行，所以调色板或 `session.json` 的改动要等下一次登录器启动（注销或重启）才体现，`nixos-rebuild switch` 不会刷新 `/var/lib/dms-greeter/`。排查时先看该目录的时间戳，再怀疑配置。
- **已知边界：** 在图形设置里改 `wallpaper_scheme`（写入 `~/.local/state/noctalia/settings.toml`）不会改变登录界面，因为该值在构建期就被读定；要两边一致只能改 `modules/desktop/noctalia/shell.nix` 后重建。
- **上游：** [duxlabs-dev/dux-greeter](https://github.com/duxlabs-dev/dux-greeter)（`quickshell/Common/Theme.qml`、`core/internal/launcher/launcher.go` 里的 `DMS_GREET_CFG_DIR`）、[dux-qml-common](https://github.com/duxlabs-dev/dux-qml-common)（`DCommon/Common/settings/SharedSettingsSpec.js`）。
- **移除条件：** dux-greeter 或 DMS 侧自己能按当前壁纸与 scheme 生成登录界面配色时，可删掉 `colors.json` 这两条生成逻辑；若换回 DMS 的登录器，则整份 `greeter-appearance.nix` 一并移除。
- **复查方法：** `python3 -c 'import json;print(json.load(open("/var/lib/dms-greeter/colors.json"))["colors"]["light"]["primary"])'` 应等于 `~/.config/gtk-4.0/noctalia.css` 里的 `accent_bg_color`；`grep -o '"currentThemeName":[^,]*' /var/lib/dms-greeter/settings.json` 应为 `"dynamic"`；`ls -l /var/lib/dms-greeter/` 的时间戳应晚于最近一次登录器启动。

### setuid 的 `pkexec` wrapper（nixpkgs 默认关闭）

- **位置：** `modules/system/polkit.nix` 的 `security.polkit.enablePkexecWrapper = true`（所有主机都导入该模块）；对应的免密规则在 `modules/desktop/dms/system.nix` 与 `modules/desktop/noctalia/default.nix`。
- **影响：** `gpu-screen-recorder` 的 nixpkgs wrapper 会把 `/run/wrappers/bin` 前置进 `PATH`，其二进制在 `gsr-kms-server` 缺少 `cap_sys_admin` 时通过 `pkexec` 提权（二进制内有 `pkexec` 与 `gsr-kms-server is missing sys_admin cap and will require root authentication` 字符串）。这个 nixpkgs 把该 wrapper 改成可选：`security.polkit.enablePkexecWrapper` 默认 `false`，`/run/wrappers/bin/` 里只有 `sudo` 与 `sudoedit`，于是 pkexec 不存在，桌面层那条免密规则永远不会被 polkit 询问到，录屏提权必然失败。
- **当前处理：** 在共享系统模块里显式打开该选项，恢复 pkexec；授权链路不变，操作仍要经过 polkit，只有规则放行或认证代理批准才继续。
- **上游：** nixpkgs 的 `nixos/modules/security/polkit.nix`（`enablePkexecWrapper` 选项，`security.wrappers.pkexec.enable` 直接取自它）；提权方式见 [gpu-screen-recorder](https://git.dec05eba.com/gpu-screen-recorder/about/) 关于 pkexec 与 `setcap cap_sys_admin+ep` 的说明。
- **移除条件：** `gpu-screen-recorder` 不再经 `pkexec` 提权（例如改为给 `gsr-kms-server` 授能力位），或该录屏流程不再使用；此时删除 `modules/system/polkit.nix` 及各主机的对应导入。
- **复查方法：** `ls -l /run/wrappers/bin/pkexec` 应存在并带 setuid 位，`pkexec --version` 能执行。**注意 `hosts/vmware` 无法验证录屏链路**：gsr 只支持 NVIDIA/AMD/Intel，在这台 VM 上会以 `gsr error: unknown gpu vendor: VMware, Inc.` 与 `failed to load opengl` 直接退出，规则无从触发；端到端验证要在有真实 GPU 的主机上做。

### WPS 的更新弹窗在 xwayland-satellite 下无法点击（`wps-update-dialog`）

- **位置：** `modules/optional/wps-update-dialog.nix` 与 `scripts/optional/wps-update-dialog/guard.py`（由 `apps/wps-office.nix` 导入）。单元名 `wps-update-dialog-guard`。
- **影响：** `wpsoffice-cn` 把「发现新版本，是否更新？」提示画成一个自绘无边框的 X11 对话框：`WM_CLASS` 属于 `et`，`_NET_WM_WINDOW_TYPE` 含 `DIALOG`，`_NET_WM_STATE` 含 `MODAL`，`_MOTIF_WM_HINTS` 关闭装饰。在 xwayland-satellite 下该窗口在 X11 栈序里落在应用主窗口**之下**（实测：弹窗 index 21，同进程另一个标题为「更新」的窗口 index 22，主窗口 index 28），合成器又不向它投递指针输入。于是点击一律被栈顶的主窗口接走，而主窗口已被 `_NET_WM_STATE_MODAL` 禁用，弹窗既点不动也关不掉，整个 WPS 不可用。对弹窗区域做 X11 命中测试时，四个采样点全部落到文档窗口，是该现象的量化证据。
- **当前处理：** `wps-update-dialog-guard` 单元轮询 X 服务器（间隔 0.5 秒），命中上述四属性组合的窗口即发送标准 `WM_DELETE_WINDOW` 客户端消息。该消息由 WPS 自己处理，实测能正常关闭弹窗并让主窗口恢复可用。
- **为什么不去改栈序：** xwayland-satellite 自己拥有栈序，客户端发起的 `XRaiseWindow`、`XLowerWindow` 与 `XConfigureWindow(stack_mode=Above)` 全部被静默忽略（调用后栈序不变且不返回 X11 错误）。「把弹窗提到主窗口之上」这条路在这台机器上走不通，`WM_DELETE_WINDOW` 才是唯一可用的干预点。
- **相关提交：** `3c28cb8`（`fix(wps): close the update dialog that cannot take pointer input`）。
- **已知取舍：** 弹窗仍会先短暂出现再被自动关闭（通常在半秒内），而不是变得可交互；若 WPS 重复弹出，守护也会重复关闭。识别刻意收紧到四个属性同时满足，普通对话框（另存为、字体设置等）不会被误关。
- **上游：** niri 通过 [xwayland-satellite](https://github.com/Supreeeme/xwayland-satellite) 提供 X11 支持；WPS for Linux 的更新提示是闭源二进制，其窗口标志没有可配置项。
- **移除条件：** xwayland-satellite（或 niri）能正确处理这类自绘模态对话框的输入路由，即弹窗可以直接点击和关闭；或 `wpsoffice-cn` 不再弹出该更新提示。届时删除 `modules/optional/wps-update-dialog.nix`、`scripts/optional/wps-update-dialog/guard.py`，以及 `apps/wps-office.nix` 中对应的导入。
- **复查方法：** `systemctl --user status wps-update-dialog-guard` 应为 active；启动 WPS 时弹窗应在约一秒内自行消失，`journalctl --user -u wps-update-dialog-guard` 出现 `closing WPS update dialog 'WPS Office'`；弹窗消失后主窗口的单元格应能正常点选、菜单能正常展开。若弹窗仍在且日志无该行，先看日志里是否停在 `X connection problem ... retrying in 5s`，那说明单元没拿到 `DISPLAY`。

### 微信的应用级输入法环境变量

- **位置：** `apps/wechat.nix` 的 `wechat-with-fcitx5`（`symlinkJoin` 加 `makeWrapper`）。
- **原因与处理：** 微信已原生支持 Wayland，仅给 `wechat` 启动入口增加 `QT_IM_MODULE=fcitx5`，不全局设置 Qt 输入法变量，也不改变图形后端。桌面项使用同一个 `wechat` 命令，因此菜单和终端启动都经过该 wrapper。
- **上游：** [微信 Linux](https://linux.weixin.qq.com/)；[Nixpkgs 微信包](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/we/wechat)。
- **移除条件：** 微信或 Nixpkgs 的启动器无需本地设置该变量即可正常使用 fcitx5 时，删除此 wrapper。
- **复查方法：** 构建对应微信包后检查 `bin/wechat` 导出 `QT_IM_MODULE=fcitx5`；应用配置后完全退出并重新启动微信，验证中文输入和候选窗。构建及 wrapper 检查不能代替实际输入验证。

### ChatGPT 的原生 Wayland 后端选择

- **位置：** `apps/codex-desktop/default.nix` 的 Home Manager `home.sessionVariables` 与 `systemd.user.sessionVariables` 中的 `CODEX_OZONE_PLATFORM`。
- **原因与处理：** `codex-desktop` 输入的 Nix wrapper 默认设置 `CODEX_OZONE_PLATFORM=x11`，覆盖了启动器原有的会话检测。将该应用专用变量设为 `auto`，同时覆盖终端和桌面菜单的启动环境：当前 niri 会话存在有效的 Wayland socket 时选择原生 Wayland，X11 会话仍沿用 X11。不全局启用 `NIXOS_OZONE_WL`，不改变其他 Electron 应用，也不覆盖现有 `linuxFeatures`。
- **上游：** [codex-desktop-linux](https://github.com/ilysenko/codex-desktop-linux)，默认值见 `flake.nix` 的 `makeWrapper`，后端检测见 `launcher/start.sh.template` 的 `append_ozone_platform`。
- **移除条件：** 上游 Nix 包不再默认固定 X11，并且原有会话检测能正常选择原生 Wayland 时，删除这两处环境变量。
- **复查方法：** 应用配置并重新登录后，`systemctl --user show-environment` 应包含 `CODEX_OZONE_PLATFORM=auto`；完全退出并重新启动 ChatGPT，确认主进程参数包含 `--ozone-platform=wayland`，并检查输入法与窗口缩放。用户自行指定的命令行或 flags 文件仍可覆盖自动选择。

### ChatGPT Community 的 Linux 电脑操控

- **位置：** `apps/codex-desktop/default.nix` 的 `programs.codexDesktopLinux.computerUseUi.enable = true`。
- **原因与处理：** OpenAI 官方 Linux 版的电脑操控目前只覆盖内置浏览器和 Chrome。`codex-desktop` 的 `computer-use-linux` 功能另外提供桌面操控界面和原生 MCP 后端，通过 AT-SPI、截图以及 `uinput`、XDG RemoteDesktop Portal 或 `ydotool` 输入来操作其他 Linux 应用。版本已支持当前使用的 Umbriel，并可用 `grim` 截图。模块选项会选择带有该功能的社区包变体，不会启用远程手机控制或远程控制服务。
- **权限边界：** `modules/system/users.nix` 已开启 `hardware.uinput.enable` 并把日常用户加入 `input` 与 `uinput` 组，因此不重复添加系统配置。Umbriel 会话仍可能通过 XDG RemoteDesktop Portal 要求逐次或持久授权；不要为了绕过确认而放宽设备权限。
- **上游：** [ChatGPT Community for Linux](https://github.com/ilysenko/codex-desktop-linux)、[Linux Computer Use 文档](https://github.com/ilysenko/codex-desktop-linux/blob/main/docs/linux-computer-use.md) 与固定版本的 [Home Manager 模块](https://github.com/ilysenko/codex-desktop-linux/blob/2538651b689f45278f197689c33cf200b221b004/nix/home-manager-module.nix)。
- **移除条件：** OpenAI 官方 Linux 版已经提供等价的原生桌面操控，并且本机不再需要社区后端时，删除该选项和本节。
- **复查方法：** 应用配置并完全退出、重新启动 ChatGPT 后，在设置中打开电脑操控，确认出现原生应用访问项并能完成一次可撤销的测试操作，例如新建并删除临时文本。若入口未出现或无法输入，先检查应用日志和门户授权；不要以浏览器操作正常代替原生桌面验证。

### WPS 的输入法与 X11 字体 DPI

- **位置：** 输入法在 `apps/wps-office.nix` 对 `wpsoffice-cn` 的 `overrideAttrs`（用 `makeWrapper` 给 `$out/bin/{et,wpp,wps,wpspdf}` 各包一层 wrapper，只导出 `QT_IM_MODULE`）；缩放走 `Xft.dpi`，值在 `modules/home/defaults/theme.nix` 由 `provide.my.x11Monitor` 所选绑定的有效缩放推导（1.5 得到 144），加载动作在 `modules/desktop/noctalia/compositor/niri/niri-config.kdl` 和 `modules/desktop/dms/compositor/niri/home.nix` 的 `spawn-at-startup` 里；Noctalia 由 `niri.nix` 用 `@XRDB@` 占位符替换出 xrdb 的路径，DMS 直接引用包路径。选项定义在 `definition/default.nix`，主机在 `hosts/<host>/default.nix` 设置 `provide.my.x11Monitor`，`modules/core.nix` 把绑定缩放解析为 `x11DisplayScale` 并传给 Home Manager。
- **影响（输入法）：** WPS 自带一套定制的 Qt 5.12（`libQt5*Kso.so.5.12.12`），并自带 fcitx5 的 Qt 平台输入法插件 `office6/qt/plugins/platforminputcontexts/libfcitxplatforminputcontextplugin.so`，`office6/qt.conf` 也已经把 `Plugins` 指向该目录。但 Qt 不会自己选中这个插件，而会话里没有 `QT_IM_MODULE`（全局设置它会让其它 Qt 应用也走插件路径），结果 WPS 里完全打不出中文。插件说的是 fcitx5 的 DBus 接口，所以不需要 nixpkgs 的 `fcitx5-qt`：后者针对 Qt 5.15.19 编译并要求 `Qt_5.15` 符号，而 WPS 的 Qt 是 5.12.12，加载必然失败（`objdump -T` 预检结论）。
- **影响（界面缩放）：** `QT_SCALE_FACTOR` 对 WPS **无效**，这条已被实测否定：`grep -ac SCALE_FACTOR` 在 `libQt5GuiKso.so.5.12.12`、`libQt5WidgetsKso.so.5.12.12`、`libQt5CoreKso.so.5.12.12` 上都是 `0`，而同一检查在 nixpkgs 的标准 `libQt5Gui.so.5`（5.15.19）上是 `1`，说明 WPS 定制 Qt 时把该环境变量裁掉了。WPS 认的是 `Xft.dpi`（`libQt5XcbQpaKso.so.5.12.12` 里含该字符串）。但 X resources 在本机从来没人加载：xwayland-satellite 按需启动，niri 之前也没有任何 `xrdb` 调用，`RESOURCE_MANAGER` 实测为空，`~/.Xresources` 里那份 `Xft.dpi: 144` 因此一直是死配置。现在由会话启动时的 `spawn-at-startup` 等 X server 就绪后合并该文件。
- **相关提交：** `624eec3`（`fix(wps): restore CJK input and correct the UI scale in WPS`）引入输入法与最初的 `QT_SCALE_FACTOR` 尝试；`74e8f5c`（`fix(wps): load Xft.dpi into the X server instead of QT_SCALE_FACTOR`）改用 `Xft.dpi` 并接上加载动作。
- **已知取舍：** `Xft.dpi` 是 X server 级别的资源，所有 X11 客户端都读它，这正是本意（让 X11 应用匹配所选参考显示器的合成器缩放）；Wayland 原生应用不受影响。生成的 Niri 输出块会读取各显示器的显式缩放，缺省时回退到 `my.displayScale`，不再保留单独的 KDL 缩放声明。`Xft.dpi` 跟随 `provide.my.x11Monitor` 所命名的绑定；没有设置参考显示器时回退到 `my.displayScale`。X11 仍只有一份会话级 DPI 资源，因此缩放不同的显示器无法得到各自独立的 X11 DPI。Noctalia 与 DMS 的 Niri 配置都会在会话启动时加载 X resources。
- **移除条件：** nixpkgs 的 `wpsoffice-cn` 自带可用的输入法接线（上游补上 `QT_IM_MODULE`，或改成自己能选中插件）时，可以去掉对应 wrapper；如果 niri 或 xwayland-satellite 将来自己加载 X resources，可以删掉 Noctalia `niri-config.kdl` 与 DMS `home.nix` 的 `spawn-at-startup`，以及 `niri.nix` 的 `@XRDB@` 占位符。`my.displayScale` 在没有其它使用者后可以一并移除。
- **复查方法：** `xrdb -query | grep Xft.dpi` 应返回 `Xft.dpi: 144`（本机没有 xrdb，可用 `nix shell nixpkgs#xorg.xrdb` 临时取用）；`grep -a QT_IM_MODULE /nix/store/*-wpsoffice-cn-*/bin/wps` 应命中 wrapper；启动 WPS 后界面字号应与 Dolphin、Kate 等原生应用相当，切换 fcitx5 能输入中文且候选窗出现。若 `Xft.dpi` 为空，先确认 niri 配置里那条 `spawn-at-startup` 是否通过 `niri validate`，以及 X server 是否已经启动。

### flake-file 生成两个入口

- **原因：** Nix 在模块求值前需要字面量 `inputs`。直接导入表达式会报 `expected a set but got a thunk`。不要手工编辑生成文件，也不要用 `write-inputs` 覆盖共享清单。
- **位置：** 根目录 `inputs.nix` 将公共声明与 `platforms/<system>/inputs.nix` 列出的附加片段合并。共用的 `flake-file.nix` 和 `outputs.nix` 为根目录和 `platforms/aarch64-linux/` 各生成一份 `flake.nix`，各自使用同目录的 `flake.lock`。
- **更新：** 在仓库根目录暂存输入或元数据改动，运行下方对应入口的生成命令。共享改动需运行两条命令。审核并暂存生成文件。仅补齐变更的输入时，用 `nix flake lock` 或 `nix flake lock '.?dir=platforms/aarch64-linux'`。有意更新整个平台的依赖时，分别用 `nix flake update` 或 `nix flake update --flake '.?dir=platforms/aarch64-linux'`，只审核并暂存目标锁文件。
- **上游：** [Nix 手册：flake inputs](https://nix.dev/manual/nix/2.35/command-ref/new-cli/nix3-flake#flake-inputs)；[NixOS/nix#15132](https://github.com/NixOS/nix/pull/15132) 曾提议允许非平凡输入表达式，但未合并即关闭。[flake-file v0.8.0](https://github.com/denful/flake-file/releases/tag/v0.8.0) 由 `inputs.nix` 中的 `flake-file.url = "github:denful/flake-file/v0.8.0"` 与 `flake.lock` 中的 tag commit 共同固定。非 flake-parts 集成方式遵循上游[传统 flake 迁移指南](https://github.com/denful/flake-file/blob/v0.8.0/docs/src/content/docs/tutorials/migrate-traditional-flake.mdx)。
- **移除条件：** 如果原生 Nix 支持输入表达式，且当前 NixOS 工具链仍能按预期求值与锁定配置，则移除生成器。也可以用另一个能保留显式所有者局部声明、两个静态 `flake.nix` 与防漂移检查的确定性生成器替代 flake-file。若不再需要所有者局部输入片段，先删除这些片段与 `inputs.nix`，再移除本记录。
- **验证：** 两个入口均可在任一支持的平台上维护。下例在 x86 上执行；若在 ARM 上执行，将两处 `checks.x86_64-linux` 改为 `checks.aarch64-linux`。重新生成不应再改动文件，两个比较都应输出 `true`，检查和元数据命令均应成功。

  ```sh
  nix run .#write-flake
  nix run '.?dir=platforms/aarch64-linux#write-flake'
  nix-instantiate --eval --strict --expr '(import ./flake.nix).inputs == (import ./inputs.nix "x86_64-linux")'
  nix-instantiate --eval --strict --expr '(import ./platforms/aarch64-linux/flake.nix).inputs == (import ./inputs.nix "aarch64-linux")'
  nix build --no-link --no-update-lock-file .#checks.x86_64-linux.check-flake-file
  nix build --no-link --no-update-lock-file '.?dir=platforms/aarch64-linux#checks.x86_64-linux.check-flake-file'
  nix flake metadata --no-update-lock-file
  nix flake metadata --no-update-lock-file '.?dir=platforms/aarch64-linux'
  ```
