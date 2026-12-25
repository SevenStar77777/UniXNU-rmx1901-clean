# rmx1901 移植矩阵：官方四表 + 本机逐阶段状态 + 执行队列

- 用途：把官方文档的四张表固化进仓库，并把每张表逐行标注“本机到底走到哪、依据是什么”，任何 Agent 拉仓库即可接手。
- 边界：标 `[真机]` 的必须是本机屏摄/产物哈希可查的事实；`[历史]` 指旧仓或交接记录里的结论，未在本仓复现；`[无据]` 表示没有任何观测支撑，不得写成已完成。
- 相关锚点：`docs/ANCHOR.md`（三仓版本与哈希）、`docs/ufs-sdm710.md`（存储常量）、`docs/evidence/`（每版单变量记录）。

## 表 1：整机移植总流程（官方 8 步）

| 步骤 | 名称 | 内容要点 | 完成结果 | 本机状态 |
|---|---|---|---|---|
| 1 | 收集设备输入 | SoC、CPU 拓扑、RAM 保留区、中断控制器、存储、面板、触控、无线、固件版本 | 硬件清单 + 缺失输入列表 | 部分：`docs/hardware-inventory.md`；面板/触控型号、RAM 窗口仍缺 |
| 2 | 选择共享支持 | SoC 共享支持、OS profile、组件仓、UEFI 固件 | 已选仓库及精确版本 | 完成：见 `docs/ANCHOR.md` |
| 3 | 创建设备仓库 | `board.toml`/`feeds.toml`/defconfig/DTS/`porting.toml` | 可解析配置 | 完成（本仓） |
| 4 | 解析并检查构建配置 | 解析 target 树、核对组件、源码 pin、补丁顺序 | 构建配置无误 | 完成：CB0 记录 `docs/evidence/cb0-*` |
| 5 | 准备硬件描述和固件 | XNU ADT 的板级 DTS + 启动镜像固件 DTB | 可构建的固件配置 | 完成：`dts/rmx1901.dts` + ADT sidecar |
| 6 | 按依赖顺序适配驱动 | 每项留配置与验证记录 | 各驱动验证记录 | 进行中：存储已达根卷（v323 `[历史]`），显示/输入未开始 |
| 7 | 构建并启动 | kernel→package→固件→payload→userdata→启动镜像 | 设备能启动 | 进行中：v325/v326 `[真机]` 已刷入 |
| 8 | 完成并发布 | 核对受版本控制文件、检查记录、发布审核 | 仓库发布 | 未开始 |

## 表 2：驱动适配依赖顺序（官方）

| 顺序 | 能力 | 需检查的实现 | 本机状态 |
|---|---|---|---|
| 1 | CPU、中断、定时器、RAM、DMA | ArmDTPlatform、ArmCpu、ArmSmmu4K、SoC DTSI | 已接入 `[真机]`：v323 起内核进入平台专家、BSD init |
| 2 | 存储、根卷、持久 Data | ShengUfs、RamBlock、VirtioMmioBlock、VerifiedRoot | **半完成**：v323 发布根卷并跑起 launchd `[历史]`；v325 回归（仅 disk0）`[真机]`；v326 待确认 |
| 3 | 帧缓冲、刷新、亮度 | GopFramebuffer、DisplayTimingProbe、AppleARMBacklight、GeniI2c | 全缺 `[无据]` |
| 4 | 触控与实体按键 | QcomGeniSpi、ShengNovatekTouch、ShengHidInput、ButtonProbe | 全缺 `[无据]` |
| 5 | GPU 与 Metal | Adreno616（本机为 616，非 740）、AdrenoMetal、SDM710 平台件 | 无 KMD `[无据]`；不在当前可达路径 |
| 6 | Wi-Fi / 蓝牙 / USB | Ath12k（本机非此芯片）、UART.SK、AppleUSBXDCI | 内核侧 USB debug 缺；不建安卓侧 adb 通道 |
| 6a | 基带与移动网络 | QcomBaseband、QRTR、IPA/GSI | 未开始 |
| 7 | DSP、音频、电池、调频、平台电源 | AdspProbe、AudioProbe、ShengBattery | 未开始；`arm64_platform_sleep_hook` 已由 `kits/rmx1901/PowerHooks.c` 提供 `[真机]` |
| 8 | OS 服务和打包 | SoftwareAES、AppleKeyStoreState、XnuPrelink、DarwinBoot | 已接 `AppleKeyStoreState`；`aks=1` 需配 KeyStoreProbe 才有效 |

**对官方顺序的一处本机补充**：顺序 2→3 之间必须插入一项「watchdogd 启动策略」，否则 launchd 拉起 SpringBoard 后会被 `watchdogd` 以 `EXC_RESOURCE` 杀掉，显示即使做完也看不到 present。见下表 Q1。

## 表 3：存储（UFS）七个验证阶段

| 阶段 | 完成条件 | 本机状态与依据 |
|---|---|---|
| 硬件清单 | 控制器/PHY/时钟/复位/电源/SMMU 参数有来源 | 完成：`ufshc@1d84000`、`phy@1d87000`、stream `0x100` mask `0xf`，见 `docs/ufs-sdm710.md` |
| 控制器访问 | 寄存器可读，时钟与链路状态符合初始化方式 | 完成 `[历史]`：旧 fork 已读到容量与 LUN |
| DMA 与命令 | 缓冲区可达，命令完成与失败均被处理 | 完成，但依赖 SMMU 旁路修复（`patches/shengufs/0002`） |
| 块读取 | 容量与已知数据块匹配所选 LUN 与逻辑块大小 | 完成：Data seed 786432×4096=3 GiB `[真机 v325]` |
| 根卷 | GPT 与根卷窗口边界正确，根卷挂载并启动用户态 | v323 达成 `[历史]`（launchd/watchdogd 已跑）；v325 回归；v326 待确认 |
| 持久化 | 写入落在分配 Data 区，重启后保留 | 未验证 `[无据]`：`data-reset=1` 仍是一次性重建 |
| 性能 | 同 LBA 读取不低于主线 Linux（队列深度 1/8/32 × 4K/16K/128K/1M） | 未测 `[无据]` |

## 表 4：启动验证顺序（官方 7 阶段）

| 阶段 | 目标 | 关键判据 | 本机状态 |
|---|---|---|---|
| 1 | UEFI | 进 shell/菜单，framebuffer 或串口有输出，块设备可见 | 完成 |
| 2 | UniXNU | 菜单出现、`UNIXNU:` 行、配置解析成功 | 完成 |
| 3 | 负载 | 读 `unixnu.toml` 与负载，哈希一致，ADT sidecar 在内核旁 | 完成 `[真机]`：v326 回读 boot 分区 `KERNEL~1.MAC` sha 与 payload 一致，`sig=True dig=True` |
| 4 | DarwinBoot | 校验内核/ADT/trust cache，退出 boot services，EL1 | 完成 `[真机]` |
| 5 | 内核入口 | XNU 到平台专家，`/cpus`、`/arm-io` 存在 | 完成 `[真机]` |
| 6 | 存储与根卷 | 发布 `OS`/`SystemOS`，根卷 UUID 匹配，launchd 启动 | v323 达成 `[历史]`；v325 回归 `[真机]`；**v326 待确认** |
| 7 | 用户态 | launchd 运行、Data 卷挂载、显示服务或控制台有输出 | launchd 运行过 `[历史]`；SpringBoard 未 checkin（watchdogd `EXC_RESOURCE`）；显示输出缺 `[无据]` |

## 执行队列（唯一允许的推进顺序）

每项只改一个变量，每项必须给出「依据文件/commit → 改动 → 屏上判据」，判据不出现就不进入下一项。

| 序 | 项 | 现状 | 依据 | 屏上判据 |
|---|---|---|---|---|
| Q0 | UFS 根设备 | v326 已刷、结果未回报 | 设备自有 `SmmuTakeover.h` 的 `p.bypassed`（`patches/shengufs/0002-smmu-bypass-reuse.patch`） | 出现 `dev_init:303: disk1`，且无 `NativeUfs: root bring-up failed` |
| Q1 | watchdogd 策略真正生效 | 代码已链接、参数名不匹配、静默失败 | `kern_exec.c:8202` 调用；`package/BootWatchdogPolicy.c:430/432` 读 `disable-watchdogd`/`lite`；`:571` 三者全 0 时静默 return | 出现 `sheng bring-up watchdogd launch policy: 0`；watchdogd 不再 EXC_RESOURCE |
| Q2 | launchd 首个 fatal | 未定位（`vm_shared_region_start_address` 失败 / ASL 二次初始化两条候选） | v317 起的既有报错 | EXC_RESOURCE 之前那条 fatal 消失 |
| Q3 | 显示链路 | 全缺，且 `-v` 强制 console text 使 `isMainDisplay()` 为 false | 表 2 顺序 3 | 去 `-v` 且 GopFramebuffer 起来后 backboardd 能 present |
| Q4 | 输入 | 全缺 | 表 2 顺序 4 | 锁屏可交互 |
| Q5 | 内存窗口 | `dram_size=0x7e2c0000` 为旧值，本机 6 GiB | 本机 dts/GPT 复算 | 与 UEFI 报告一致 |
| Q6 | `aks=1` + KeyStoreProbe | 单加无效 | 表 2 顺序 8 | KeyStore 初始化行 |
| Q7 | 内核侧 USB debug | 缺 | 表 2 顺序 6；禁止安卓侧 adb 通道 | `usb-peek` 类输出 |
| Q8 | 身份切 iPhone X / iOS 16.7.16 | 现为 iPad7,1 / 21H461 | 参考仓建议先跑通再换 target | 切换后 Q0–Q2 判据仍成立 |

```
Q0 UFS根设备 ─┬─ Q1 watchdogd ─┬─ Q2 launchd fatal ─┬─ Q3 显示 ─┬─ Q4 输入 ─┬─ 锁屏
(v326待确认)   │                │                    │           │           │
               └ 若仍无 disk1：只查 RootWindowRead/TransferPoll/RootCommands 三个头文件漂移
```

## 基线裁定：V203 快照与当前 clean 基线的关系（2026-12-25 修订）

- **V203 快照存在**：Windows 本机 `E:\v203` 下保留了 `v203-avb.img`、`v203-raw.img`、`kernel.macho`、`kernel.macho.adt`、`data-seed.dbr`、`toml-new.txt`、`build203.ps1`。此前“没有 v203 快照”的说法只查了云主机 `/home/user`，现正式撤销；哈希清单见 `docs/evidence/v203-windows-snapshot.md`。
- **它是二进制/启动镜像快照，不是源码快照**：`build203.ps1` 以 `E:\v202\v202-raw.img` 为底，只替换 FAT 中的 `UNIXNU~1.TOM` 与 `KERNEL~1.MAC`，ADT/seed 不变。没有找到 v203 对应的源码树、git commit、tag 或编译日志，当前 clean 仓无法直接从源码重建同源 v203 内核。
- **v203 的配置与行为**：`args = "-v native-ufs-root=1 cpus=1 data-persist=2"`；相对 v202 内核只读字符串比对，v203 新增了 `==V203 persist: state=%lu gpt=0x%lx pages=%lu first_lba=%lu writes=%lu err=%lu`，说明它是 v190–v233 自建 store 取证期的一次 persist 诊断构建。
- **因此它的可用定位**：v203 可以作为“旧实验最后一条二进制/参数对照物”，用于 A/B 或追溯；它不能作为无自研痕迹、可复现的源码基线。旧交接记录仍保留 v190–v233 属于退步/取证期的判断（约 44 版空转，v234 只剩 4 个 boot task）。
- **当前 clean 仓仍以官方模板重建源码与配置**：`board.toml` 与 v323 tag 逐字一致（`sheng-smp=1`、`cpus=8`、`data-reset=1`），`package/` 取自 `v323-data-reset-baseline`，不叠加 v323 之外的参数；v325/v326 是单变量候选。v203 的 `cpus=1`/`data-persist=2` 与当前 `board.toml` 不同，若要把行为基线切到 v203 参数，必须作为独立单变量实验并记录哈希对照，不能直接假设等价。
- 若确要设“已知可用基线”做回归对照，继续用有源码 tag 的 v317/v323；若要做 v203 A/B，直接使用 `E:\v203\v203-avb.img`（SHA-256 `aeb734...`）并另开单变量记录。
