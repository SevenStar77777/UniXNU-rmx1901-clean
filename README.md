# UniXNU-rmx1901 — realme X（RMX1901 / SDM710）干净设备仓

把 **realme X（RMX1901，Qualcomm SDM710）** 移植到 UniXNU 的可复现设备仓。按 UniXNU 官方 [Port a device](https://unixnu.com/porting/) 文档与官方 format-2 设备模板组织；当前 OS profile 为 **iPadOS 17.7.11（21H461）/ iPad7,1 / arm64**，长期身份目标是 **iPhone X（iPhone10,3）/ iOS 16.7.16**。

> 本仓的“干净”指：重新按官方模板建立配置、补丁、证据与构建边界，不搬运旧仓的 `drivers/`、`uefi/`、`fix/`、镜像和缓存。它不是“把某个旧版本原样复制过来”的仓库，也没有把旧仓历史里的真机结果写成当前仓已经复现的结果。

## 1. 设备与目标

| 项 | 值 | 说明 |
| --- | --- | --- |
| 设备 | realme X / RMX1901 | 已解锁 BL，boot 分区 64 MiB，非 A/B |
| SoC | Qualcomm SDM710（2× Cortex-A75 + 6× Cortex-A55） | 复用 `UniXNU-sdm710-common` 与 `shengufs` 的 SDM670/SDM710 常量 |
| 存储 | UFS 2.1 | `ufshc@1d84000`、`phy@1d87000`；stream `0x100` / mask `0xf` |
| 内存 | 标称 6 GiB；当前 DTS 只描述 `0x80000000` 起 `0x7e2c0000`（约 1.97 GiB） | 真实可用连续区间仍未实测，禁止照抄 sirius 的 `0xaa000000` |
| 面板 | 1080×2340；framebuffer 保留区 `0x9c000000 + 0x2300000` | rowBytes/像素格式仍需实测确认 |
| GPU | Adreno 616，当前无 KMD | 完整 GPU 渲染桌面不在当前可达路径；现实目标是 GOP/CPU 拷贝的 legacy display 路线 |
| 当前 OS profile | `ipados-17.7.11-21H461`（iPad7,1，Darwin 23.6.0 / xnu-10063.141.1） | 长期目标设备身份为 iPhone X / iOS 16.7.16，尚未切换 |
| 唯一双向日志通道 | USB（内核侧 QcomDwc3 路线） | 不建 TWRP/安卓侧 adb 通道；当前阶段主要靠 framebuffer console |

## 2. 基线裁定：V203 快照（`E:\v203`）与当前 clean 基线

- **V203 快照确认存在（Windows 本机 `E:\v203`）。** 2026-12-25 复核：`v203-avb.img` 67,108,864 B，SHA-256 `aeb734180958c5e607b6d65372c5c698035cfd0fe324ba35c82df8537c49e6d3`；`v203-raw.img` 64,376,832 B，SHA-256 `57cbf55118df09a008956d0d4124db81496a0fdfb1396dc085b689deb96a607a`；`kernel.macho` 51,249,152 B，SHA-256 `d3e07b7d85e6c841538030d3b4739d739c41812e2cf94fbdb164528e44acd541`；`toml-new.txt` 的 args 为 `-v native-ufs-root=1 cpus=1 data-persist=2`。此前只查云主机 `/home/user` 而写“没有 v203 快照”的结论已撤销，完整清单见 [`docs/evidence/v203-windows-snapshot.md`](docs/evidence/v203-windows-snapshot.md)。
- **但它是二进制/启动镜像快照，不是源码树快照。** `E:\v203\build203.ps1` 记录：以 `E:\v202\v202-raw.img` 为底，仅替换 FAT 中的 `UNIXNU~1.TOM`（v203 toml）和 `KERNEL~1.MAC`（v203 kernel），ADT/seed 不变；没有找到 v203 对应的源码树、git commit、tag 或编译日志，当前 clean 仓无法直接从源码重建同源 v203 内核。
- **v203 的定位**：相对 v202 内核做只读字符串比对，v203 新增 `==V203 persist: state=%lu gpt=0x%lx pages=%lu first_lba=%lu writes=%lu err=%lu`；它是 v190–v233 自建 store 取证期的一次 persist 诊断构建。旧交接记录仍把 v190–v233 记为退步/取证期（约 44 版空转，v234 只剩 4 个 boot task）。因此 v203 可作为“旧实验最后一条二进制/参数对照物”，但不能当作无自研痕迹的源码基线。
- **现存有快照且有真机记录的源码锚点仍是 v317 和 v323**（旧设备仓 `devpkg3` tag）。v323 首次到 `Early boot complete. Continuing system boot.`，随后 `watchdogd` 以 `EXC_RESOURCE` 退出并报 SpringBoard check-in 超时。
- **本仓的“干净”来自重新建立构建与配置边界，不是改版本号。** `board.toml` 与 v323 tag 逐字节一致（SHA-256 `2ea11c656254255ace1c1cf4f9fc7ef03e7ba42e046527ddd126f59b256a2412`）；`package/` 取自 `v323-data-reset-baseline`，不包含 v324 的 `rmx1901-spawn-log` 改动。v325/v326 是此之上的单变量构建候选。v203 的 `cpus=1`/`data-persist=2` 与当前 `board.toml`（`cpus=8`、`data-reset=1`）不同；若要把行为基线切到 v203 参数，应另开单变量实验并记录哈希对照，不能直接假设等价。
- 若确要设“已知可用基线”做回归对照，继续用有源码 tag 的 v317/v323；若要做 v203 A/B，直接使用 `E:\v203\v203-avb.img`。完整裁定见 [`docs/BRINGUP-MATRIX.zh-CN.md`](docs/BRINGUP-MATRIX.zh-CN.md) 的“基线裁定：V203 快照与当前 clean 基线的关系”。

## 3. 当前状态（截至 2026-12-25）

| 项 | 状态 | 依据 / 边界 |
| --- | --- | --- |
| CB0 配置解析检查 | 通过 | `defconfig`、`status --json`、`tree`、`porting-record.py check` 13 个结构化 area 全部成功，见 `docs/evidence/cb0-*` |
| v325 构建候选 | 已产出 | 打开 ShengUfs SDM670 per-SoC 常量块（`-DUFS_SOC_SDM670=1`）；见 `docs/evidence/v325-ufs-soc-constants.md` |
| v326 构建候选 | 已产出 | 在 v325 基础上复用固件遗留的 SMMU TYPE=1 bypass stream group；见 `docs/evidence/v326-smmu-bypass-reuse.md` |
| v325 真机 | 回归，仅见 `disk0` | 最新状态见 `docs/BRINGUP-MATRIX.zh-CN.md` 表 2/表 3 |
| v326 真机 | 已刷，结果待回报 | 待确认 `SmmuTakeover.h` 的 `bypassed=true` 与根卷发布；`hardware_tested` 在证据补入前保持未完成 |
| v203 Windows 快照 | 产物存在，已核对哈希 | `E:\v203`，仅二进制/AVB 快照；无源码树，真机结果无新记录；见 `docs/evidence/v203-windows-snapshot.md` |
| v323 历史结果 | `Early boot complete`，随后 SpringBoard watchdog 超时 | 旧设备仓 tag `v323-data-reset-baseline`，不是本仓新复现结果 |
| 显示 / 输入 / 完整用户态 | 未开始或缺失 | 无 `GopFramebuffer`、无 `ShengHidInput`、无 Adreno KMD；见矩阵 Q3/Q4 |

**证据标签约定**：`[真机]` 必须能在本仓 `docs/evidence/` 或真机记录中查到；`[历史]` 指旧仓/交接记录中的结论，未在本仓复现；`[待验证]` 是候选，不得写成已完成。当前所有 v325/v326 真机结论以 `docs/evidence/` 与 `docs/BRINGUP-MATRIX.zh-CN.md` 的更新为准。

## 4. 从零开始的工作过程（精简时间线）

> 更细的版本号和屏摄证据见 Windows 交接文档 `RMX1901-UniXNU-交接总览-截至v324.md` 与 `docs/evidence/`。下面是新接手者需要知道的主线。

| 阶段 | 时间 | 做了什么 | 结果 / 教训 |
| --- | --- | --- | --- |
| 0. 可行性、IPSW、工具链 | 11 月底–12-12 | 选 UniXNU 路线；取 iPad7,1 / 17.7.11 (21H461) IPSW 与 SystemOS/Cryptex1；搭本地 Linux 构建链 | 云主机 2 核/3.9 GiB 跑不动完整 LLVM，改用现成交叉工具链 + 精简宿主包装 |
| 1. UEFI 固件层跑通 | 12-13–12-15 | 修 `rmx1901Pkg`：改用 SimpleFbDxe、Debug 构建；补 `RamManagerLibNull` 与 `RamManagerNull.c` 未初始化指针 bug | 进入 `UniXNU Boot Manager 0.1.0` 菜单；`SILICIUM_UEFI.fd` 必须恰好 `0x200000` 字节 |
| 2. 官方 format-2 设备仓与首次内核构建 | 12-15–12-16 | 按模板建 `board.toml`/`porting.toml`/DTS/defconfig；选 ShengUfs；per-SoC 常量表接到 `-DUFS_SOC_SDM670=1` | `defconfig → fetch → status → tree` 跑通；产出第一版 payload |
| 3. 日志上屏、UFS、APFS | 12-16–12-17 | framebuffer console 补丁；UFS 初始化、PRDT/DMA、门铃/完成路径；v48 首次解析 APFS | v48 第一次看到 `disk0 4096B × 806400`、`nx_mount ... largest xid 14` |
| 4. 错误 manifest 与二进制插桩 | 12-17–12-18 | 先做了不合规的 61 window manifest；后用自写 AArch64 汇编编码器对 `kernel.macho` 插桩 | 官方格式是 **2 window + 2 object**；v86–v109 二进制插桩破坏启动路径，全部判死 |
| 5. 回到官方根交付 | 12-18 | 读官方 `docs/concepts/userdata.md`；生成 SHNGROOT v2（OS + SystemOS 两窗口，`.vroot` 两对象）；v110–v112 修 GPT/media offset 与等待硬门 | SystemOS 发布成功；OS 窗口的 GPT/媒体块 0 问题继续追 |
| 6. 根卷 / Data / launchd boot tasks | 12-19 | 打通 root/SystemOS cryptex、firmlink、Data seed；v140 dyld 共享缓存只对 pid 1 放行；v171 Data seed 随 payload 以 packed RAM disk 携带；v183/v189 launchd 打印完整 boot task 表，停在 `tzinit` ENOENT | 子进程可运行且退出码正常；`tzinit` 退出 30 是官方合格线的一部分 |
| 7. v190–v236 退步与复盘 | 12-19–12-22 | v190–v200 尝试二次 exec launchd；v200–v233 自建 store 环形取证（v203 即其中 persist 诊断构建，见 `E:\v203`）；v221/v223 时间驱动看门狗；v228 每 syscall printf；v232/v233 扩 512 块窗口；v234 只剩 4 个 boot task | 约 44 版空转；官方现成诊断（`boot-progress=2`、`build-tag=` 等）没有先用。v236 找到 dyld cache 只对 pid 1 放行 |
| 8. launchd `brk #1` 定位 | 12-22–12-23 | v237–v256 捕获 `SIGTRAP / namespace 2 subcode 0x5`；v256 在 Windows 从 SystemOS DMG 解出 54 个 dyld cache 分片，离线匹配 `libsystem_platform.dylib` | 断言文本为 `BUG IN CLIENT OF LIBPLATFORM: asl fd already initialized`；不是文件系统或签名失败 |
| 9. 用户态推进与取证期 | 12-23–12-24 | v273 修 cookie/PSCI；v274 首次进入用户态（pid 85）、`cpus=2` 反而更早停；v275–v278 强制复位/信标路线；v279 实测带宽 6–18 MiB/s、确认是 43 秒停住而非很慢；v284–v286 idle 探针把 boot 弄停；v300–v306 遇到 AMFI PMGR/no PMGR、waitq panic、lowdisk/ENOSPC、trustcache、driverkitd `EXC_RESOURCE` | `cpus=1` 必须保留；禁止在关键路径加 idle 探针；问题转向 Data 生命周期、PMGR/AMFI、NativeUfs 槽位与 watchdog |
| 10. 根挂载收口到 v323 | 12-24–12-25 | v307–v315 追踪 SystemOS 双匹配与 `offline owner SystemOS mount failed: 80`；v316 Data 卷挂载但 dyld 共享缓存 CT policy 被拒；v317 dyld cache 签名通过但 `shared_region ... vm_shared_region_start_address() failed`；v318 128 MiB seed + `unencrypted data volume not allowed`；v320 冻结；v321 去偏离参考的诊断补丁；v322 去 rmx 专用 NativeUfs 心跳噪声；v323 加一次性 `data-reset=1` 建持久 Data store | v323 到 `Early boot complete. Continuing system boot.`；之后 `watchdogd` `EXC_RESOURCE`，`no successful checkins from com.apple.springboard`。v323 是旧仓最后已知可用基线（tag `v323-data-reset-baseline`） |
| 11. v324 阴性结果与干净仓 | 12-25 | v324 改无前缀看门狗参数 + sirius 风格 SPAWN 日志：真机仍 watchdog 超时，无 SPAWN、无策略行；随后按官方模板另建本仓，导入 v323 `board.toml`/`package/`、v325/v326 单变量构建 | v324 不能算成功；本仓 CB0 通过；v325 回归，v326 等真机回报 |

### 4.1 当前唯一推进队列

不要把“补组件/加参数”当主线。按官方四表拆出的顺序见 [`docs/BRINGUP-MATRIX.zh-CN.md`](docs/BRINGUP-MATRIX.zh-CN.md)，当前队列摘要：

```
Q0 UFS 根设备 ─┬─ Q1 watchdogd 策略生效 ─┬─ Q2 launchd 首个 fatal ─┬─ Q3 显示链路 ─┬─ Q4 输入 ─┬─ 锁屏
(v326 待确认)   │                         │                         │              │           │
               └ 若仍无 disk1：只查 RootWindowRead/TransferPoll/RootCommands 漂移
```

- **Q0**：v326 复用固件遗留 SMMU bypass；判据是出现 `dev_init:303: disk1` 且无 `NativeUfs: root bring-up failed`。
- **Q1**：`BootWatchdogPolicy.c` 只解析无前缀 `disable-watchdogd`/`lite`，不解析 `sheng-*`；当前参数名与参考 sirius 不同，不能混用。判据是出现 `sheng bring-up watchdogd launch policy: 0`。
- **Q2**：launchd 首个 fatal 仍未定位；`vm_shared_region_start_address()` 失败与 ASL 二次初始化是两条候选，不能写成结论。
- **Q3**：显示全缺，且 `-v` 会让 DarwinBoot 进入 console text mode，导致 `isMainDisplay()` 为 false、backboardd 不 present；显示阶段必须去 `-v` 并按参考接 GopFramebuffer legacy display。
- **Q4–Q8**：输入、内存窗口、`aks=1` + KeyStoreProbe、内核侧 USB debug、身份切换，见矩阵。

## 5. 参考仓库得到的信息

| 仓库 | 定位 | 对本项目有用的结论 | 不能照搬的边界 |
| --- | --- | --- | --- |
| `HuajiFruit/UniXNU-sirius` @ `ac0c900`（主参考） | SDM710，U-Boot，iPad7,1 / 17.7.11 | 同 SoC 最高完成度参考；双 bank 内存、`GopFramebuffer` + `NativeLegacyDisplay`、`ShengHidInput`、`offline-legacy-*`、`boot-progress=2`、SPAWN 日志、SpringBoard 不再 crash-loop 的思路 | 面板是 1080×2240，我们是 1080×2340；`dram_size=0x17d6c0000`/`owned_memory_size=0xaa000000` 与本机硬件不同，禁止盲抄；它用 `sheng-disable-watchdogd`/`sheng-lite`，不能套到 alioth 版策略 |
| `FFT-infra/UniXNU-alioth` @ `8540a26` | SM8250，Mu-Silicium UEFI | `package/BootWatchdogPolicy.c` 与我们旧包逐字节一致，解析 `disable-watchdogd`/`lite` 并写 launchd disabled.plist；存储/root/用户态启动顺序；`aks=1` 必须配 `KeyStoreProbe` | SM8250 有 Adreno650/PM4，我们无 GPU KMD；`aks=1` 只加参数无效 |
| `vildangil/UniXNU-Dizi-Ruan` @ `a7a5c28`（显示结构参考） | SM7435，Mu-Silicium UEFI | 无 GPU KMD 的 GOP legacy display 路线：`build-gop-legacy-display.py`、`board.toml:134-155`、`LegacyDisplayProbe.cpp`、GopFramebuffer 后端、`offline-legacy-*` 参数；明确记下不要 `-v` | 不同 SoC，不是同 SoC 成功证明；display text fixup 必须用本机 21H461 SystemOS 重新核验 |
| `UniXNU/ShengUfs`（官方存储组件） | per-SoC 常量表、root window、verified-root | `-DUFS_SOC_SDM670=1` 常量；stream `0x100`/mask `0xf`；root window 发布与校验边界 | 常量必须用本机 DTB/厂商资料核对，不能跨 SoC 抄流 ID |
| `rmx1971` 设备记录 | 硬件交叉参考 | 仅用于 SoC/板级硬件对照 | 它走 U-Boot，路线与本项目不同，参考价值低，不作为成功证据 |

官方文档关键结论：

- SHNGROOT 是 **2 window（OS / SystemOS）+ 2 object（`.vroot`）**，首个 window 从 `0x100000` 开始。
- `/chosen/boot-manifest-hash` 缺失会让 `/sbin/mount` 退出 66；官方支持 `[dt_patch]` 或内核 `CONFIG_XNU_OWNER_BOOT_MANIFEST`（当前用内核发布）。
- Data：`data-persist=2` 才开写；`data-reset=1` 每次启动重建；seed 小于 2 GiB 会被拒写；`--skip-setup` 可写 SetupDone/BKNoWatchdogs 并建 `containers` 目录。
- 调试：官方已有 `boot-progress=1/2`、`build-tag=`、`boot-ui-focus=`、`boot-ui-chrono=1`；官方 QEMU 自测路径（`package/Scripts/smoke.sh`、`qemu-run.py`）可用于用户态复现。
- 官方验收脚本把 `tzinit[17] exited, status=30` 作为合格线的一部分，不应误判为异常。
- 官方 `docs/porting/device-repository.md` 要求设备仓发布时添加并验证 GitHub topic `unixnu`（本仓已设置）。

## 6. 仓库结构

- `board.toml`、`porting.toml`、`feeds.toml`、`unixnu.lock` — format-2 板级描述、移植记录、源 pin 与锁文件。
- `configs/rmx1901_defconfig` — 当前内核配置（`NATIVE_UFS=y`、`NATIVE_RAM_BLOCK=y`、`NATIVE_VIRTIO_BLOCK=y`、`NATIVE_AES=y` 等）。
- `dts/rmx1901.dts`、`boot/rmx1901.toml` — 设备树与启动配置。
- `package/` — 板级打包 C 文件（`BootProgress.c`、`BootWatchdogPolicy.c`、`BootDiagExport.c`、`BootProgressStubs.c`、`Rmx1971Pmgr.cpp` 等，来自 v323 基线）。
- `patches/` — XNU / ShengUfs / UniXNU / 设备级补丁；`patches/xnu/0001-arm-init-attach-framebuffer-console.patch` 是当前保留的 framebuffer console 补丁。
- `kits/rmx1901/PowerHooks.c` — 板级 `arm64_platform_sleep_hook` 静态链接钩子。
- `scripts/` — 官方 `package.sh` 与设备本地辅助脚本（`apply-build-tree-patches.sh`、`apply-ufs-soc-constants.sh`、`build-rmx1901-power-hooks.sh`、`parse-vendor-dtb.py` 等）。
- `docs/BRINGUP-MATRIX.zh-CN.md` — **官方四表 + 逐阶段本机状态 + 执行队列 + V203/clean 基线裁定**，接手先读。
- `docs/ANCHOR.md` — CB-A 锚点：三仓版本、子模块检出、产物 SHA-256 与验证边界。
- `docs/evidence/` — CB0 检查输出、v324–v326 版本记录与 `v203-windows-snapshot.md`。
- `docs/hardware-inventory.md`、`docs/ufs-sdm710.md` — 硬件事实与 UFS/SDM710 移植笔记。
- `docs/legacy/` — 旧 `devpkg3` 的记录副本，仅作溯源，不代表本仓当前状态。
- `BASELINE.md` — 旧仓 pre-v319 的 v317 快照说明（不是本仓当前构建基线）。

## 7. 官方检查与本地构建

在核心仓 `UniXNU-src`（当前锚点 `78ad63bb09ac0aed020d8d6549315c8a68828754`）中执行：

```sh
cd /home/user/UniXNU-src
./unixnu defconfig rmx1901_defconfig -D /home/user/UniXNU-rmx1901
./unixnu fetch -D /home/user/UniXNU-rmx1901
./unixnu status --json -D /home/user/UniXNU-rmx1901
./unixnu tree -D /home/user/UniXNU-rmx1901
python3 scripts/porting-record.py check --device /home/user/UniXNU-rmx1901
```

- 本仓 `board.toml` 中 `[board] example = false`。
- 提取出的固件、seed、trust-cache bundle、本地工具链路径与镜像**不提交**；`unixnu.lock` 已提交。
- 本地构建链路依赖核心仓 `UniXNU-src` 与固件仓 `/home/user/uefi-rmx1901`（Mu-Silicium，HEAD `08427148...`）；设备仓与核心仓通过 `scripts/build-boot-progress-rmx.py` 耦合，不能只拷设备仓就等价构建。
- 设备本地补丁在构建树组装后由 `scripts/apply-build-tree-patches.sh` 注入；ShengUfs per-SoC 常量由 `scripts/apply-ufs-soc-constants.sh` 控制；板级 PowerHooks 由 `scripts/build-rmx1901-power-hooks.sh` 编成静态库。
- `.github/workflows/package.yml` 仍是官方模板占位（`REPLACE/uefi-example`、`out/example`），在公开固件仓地址确定前不能直接成功打包；`.github/workflows/porting-record.yml` 的 `Device documentation` 检查已加入。

## 8. 关键产物锚点

| 产物 | 信息 |
| --- | --- |
| v203 Windows 二进制快照 | `E:\v203\v203-avb.img` SHA-256 `aeb734180958c5e607b6d65372c5c698035cfd0fe324ba35c82df8537c49e6d3`；kernel `d3e07b7d85e6c841538030d3b4739d739c41812e2cf94fbdb164528e44acd541`；args `-v native-ufs-root=1 cpus=1 data-persist=2`；无源码树 |
| 旧仓 v317 真机基线 | `317-avb.img` SHA-256 `51fb624e9ea1fff0da020941f1bef23db53e58870667cb27c7653bb1426fc0f5`；kernel `f395c89ce4d0efef4efe34d3458f96f72c163e119aaa458a02216c0c93335242` |
| 旧仓 v323 行为基线 | tag `v323-data-reset-baseline` = `e0b74d7323d7621e2957d2ca108171d7f7a87fc4`；到 `Early boot complete`，随后 watchdogd `EXC_RESOURCE` |
| v325 构建候选 | kernel SHA-256 `458e313097c65943a022f1473305bd5e89e6d92a3e53f2b44d3dadbe2c97a990`；boot `325-avb.img` SHA-256 `922d2fa453442b33a06cff7b6817ec7b6e421b6921713470c735168ac7992de3`；真机回归仅见 `disk0`（见矩阵） |
| v326 构建候选 | kernel SHA-256 `539befb1a3dbafccc3fccc45843ad74cdc68bd79e95f4e3fa5a3568ef85d1af0`；boot `326-avb.img` SHA-256 `2735fe388464f0be2a7b683964538b859d0e310dd7057bdb2240e2aa8fbcee3c`；结果待回报 |
| 旧仓 v324（阴性，冻结不进基线） | 改无前缀看门狗参数 + `rmx1901-spawn-log=1`；真机仍 watchdog 超时、无 SPAWN/策略行 |

## 9. 已知边界与不要再走的路线

- **v203 只有二进制快照（`E:\v203`），没有源码树**；可作为 A/B 对照物，但不要写成“已从源码回退到 v203”或“v203 已真机验证通过”；若要切到 v203 的 `-v native-ufs-root=1 cpus=1 data-persist=2` 参数，须单独单变量验证。
- 不要把 `sheng-disable-watchdogd`/`sheng-lite`（sirius 策略参数名）与 alioth 版 `BootWatchdogPolicy.c` 的无前缀 `disable-watchdogd`/`lite` 混用。
- 只加 `aks=1` 没有 `KeyStoreProbe` 时 `native_aks_state_enabled()` 恒为 0，不生效。
- 不要在关键路径（关中断/持锁）里 `printf` 或大 `copyin`；v243/v244/v247/v248 已多次因此 panic。
- 不要重复 v86–v109 二进制 patch `kernel.macho` 插桩；不要自建 store 环替代官方 `boot-progress=2`；不要时间驱动看门狗/强制复位信标。
- `cpus=2` 会让启动更早停；保留 `cpus=1`。
- 不要带 `-v` 期待 backboardd 正常 present；显示阶段必须去 `-v` 并接显示组件。
- GitHub Actions 全链构建路线已判死，本机/VM 本地构建；不主动发 reboot，统一 `fastboot flash boot`，先确认落盘再让设备自行重启。
- 旧仓 `SevenStar77777/UniXNU-rmx1901` 是旧 UEFI/U-Boot 线，保持不动；新工作只在本仓 `SevenStar77777/UniXNU-rmx1901-clean`。

## 10. 参考链接

- [Port a device](https://unixnu.com/porting/)
- [Device repository](https://unixnu.com/porting/device-repository)
- [Porting records](https://unixnu.com/porting/records)
- [UFS guide](https://unixnu.com/porting/ufs)
- [UniXNU-ShengUfs](https://github.com/UniXNU/ShengUfs)
