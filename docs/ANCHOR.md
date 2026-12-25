# CB-A 锚点：三仓版本、产物哈希与 v203/v323/v324 溯源

- 记录时间：2026-12-25（云主机 vm 只读盘点 + 干净仓 CB0 校验；v203 快照在 Windows 本机 `E:\v203` 另核）
- 用途：干净基线 `/home/user/UniXNU-rmx1901` 的可复现锚点。清理、重建或回归对比时，先回到本文件记录的版本与哈希。
- 重要边界：本文件只证明"这些提交/产物存在且哈希如此"。**v317/v323 的真机 Early boot complete 是旧仓与交接总览记录的历史结果，尚未在本干净仓复现；复现验收点是 CB5。** v203 只有二进制/AVB 快照，无源码树，不得写成真机验证通过或源码回退。

## 1. 三个耦合树

| 树 | 路径 | 版本（2026-12-25） | 状态/备注 |
|---|---|---|---|
| 旧设备仓（捐赠者，只读封存） | `/home/user/Doubao/chats/38460140892405762/devpkg3` | HEAD `61e66bfb9bb70c8f13670fffc76dcf71b4ab48a0`（分支 `v324-args-spawnlog`）；tag `v323-data-reset-baseline`=`e0b74d7323d7621e2957d2ca108171d7f7a87fc4`；tag `v317-baseline`=`a902e7907700a1d0f6df1a469230d1d163289f7c` | 无 git remote；v324 同时是分支名与 tag（git 有 ambiguous 警告）；保持原样不删不改 |
| 核心/构建树 | `/home/user/UniXNU-src` | HEAD `78ad63bb09ac0aed020d8d6549315c8a68828754`（分支 `v322-drop-heartbeat-noise`） | `git status` 仅未跟踪 `kits/VerifiedRoot/`；`./unixnu` 包装器可用；`defconfig -D` 后记住的设备为本干净仓 |
| 固件树（Mu-Silicium） | `/home/user/uefi-rmx1901` | HEAD `08427148f2f344615b0106922aefdfaea6f1269c`（分支 `main`，与 origin/main 同步，工作区干净） | 构建用 `--uefi /home/user/uefi-rmx1901`；`/home/user/fix/rmx1901Pkg`、`/home/user/fix2/rmx1901Pkg` 是实验副本，基线不使用；旧仓 `uefi/` 残片未导入 |

设备仓与核心仓的耦合点：核心仓 `scripts/build-boot-progress-rmx.py` 会编译设备 `package/` 的全部 4 个 C（BootProgress、BootWatchdogPolicy、BootDiagExport、BootProgressStubs）；核心仓 `patches/xnu/zzz-boot-progress.patch` 把 `sheng_boot_watchdog_policy()` 挂到 exec 路径。**只复制设备仓而不保留核心仓当前版本，无法等价构建。**

## 2. 核心子模块检出（CB0 前保存，完整清单见 `docs/evidence/cb0-core-submodules.txt`）

以下 4 个驱动/kit 停在 rmx1901 专用分支提交（`status --json` 里实际 `revision` 与声明 `pin` 不同，构建以工作区子模块检出为准）：

- `drivers/ArmCpu` = `5bac1fcc647f94f43b8b22cd0684f309d46f8256`（rmx1901-v317-baseline）
- `drivers/DarwinBoot` = `507a190548acb1eb86a3afc9c7a7e860f1e85307`（rmx1901-v317-baseline）
- `drivers/VirtioMmioBlock` = `2ea81aa98d0ddb6c9df7f92e4c1491cd38192780`（rmx1901-v317-baseline-1-g2ea81aa）
- `kits/VerifiedRoot` = `734ad5ab52bcaa2d0571a73dbd80e1ef6b7ff406`（rmx1901-v317-baseline）

其余关键检出：`AppleKeyStoreState 309cf58559f4671cc8541c9375440801a698c671`、`RamBlock 00a6e5dd6bb1709e817e13daec7986308cfb6d0f`、`SoftwareAES e060206f9128b40569edf12b46991828fa4633d3`、`ArmDTPlatform e8bd8d5de395c6cbc00d762c1bef57dbd15a448d`、`XnuPrelink 34c80648e10bb08c13c44502e165fab37342049f`。

注意：CB5 复现 v323 前**不主动跑 `./unixnu fetch` 升级/移动源与子模块**；`unixnu.lock` 已固定下列 git 源，先以当前已组装好的 `out/.../tree` 与子模块状态复现，再谈对齐 pin。

## 3. unixnu.lock 固定的 git 源

- xnu `d8b80295118ef25ac3a784134bcf95cd8e88109f`
- sdm710（57UU/UniXNU-sdm710-common）`9b997c978e954c7c1d2fa7ab07c10981676dd0da`
- edk2 `cfb93724a06ff86ff5ba971413368a7809ee42a5`
- corecrypto-2023 `11fba65b12d8830630e248dfa8344caf8b065f26`
- libdispatch `30fe6a7d945340ce69cef121132f049e810089a5`
- libplatform `a00a4cc36da2110578bcf3b8eeeeb93dcc7f4e11`
- libpthread `c0e60fb5ecfc54cf379c261d3f9572cc22ded891`
- AvailabilityVersions `933f9360f1b70dfbda5548386a3d65e0358b4f7d`
- IOStorageFamily `e45fbe30a7879e0b16e26dddb78538f1b00e0bff`

`status --json` 另显示：ShengUfs 来自 git feed `out/feeds/ShengUfs-9dc8c54d`（UniXNU/ShengUfs `8f7ea0f20edef952a62233275c2e1ac659f281e2`，**不是**旧仓 `drivers/ShengUfs` 拷贝）；sdm710 SoC 层在 `out/feeds/UniXNU-sdm710-common-f1cb4434`。

## 4. 产物哈希

### 4.0 v203 Windows 二进制快照（2026-12-25 复核；无源码树）

- 位置：Windows 本机 `E:\v203`；清单与脚本依据见 `docs/evidence/v203-windows-snapshot.md`。
- boot 镜像 `v203-avb.img`：67,108,864 B，`aeb734180958c5e607b6d65372c5c698035cfd0fe324ba35c82df8537c49e6d3`
- raw `v203-raw.img`：64,376,832 B，`57cbf55118df09a008956d0d4124db81496a0fdfb1396dc085b689deb96a607a`
- kernel `kernel.macho`：51,249,152 B，`d3e07b7d85e6c841538030d3b4739d739c41812e2cf94fbdb164528e44acd541`
- ADT `kernel.macho.adt`：14,048 B，`1f74e6af106e01de913e68bf9fe0104ae3cd03720e0c63975a3a98df1bff9278`
- Data seed `data-seed.dbr`：73,840 B，`3760403d5f9d85e50af2d8c66a654b9c758369c4cc0044e1433c3bfdcb74f3fa`
- TOML `toml-new.txt` / `toml-check.txt`：402 B，`25fad82f0977e2147571c81c381d998af48eea666bfc625dad220f67d4884423`；args `-v native-ufs-root=1 cpus=1 data-persist=2`
- `build203.ps1` 记录以 `E:\v202\v202-raw.img` 为底，只替换 FAT 内 TOML 与 kernel；v203 kernel 相对 v202 新增 `==V203 persist: state=%lu gpt=0x%lx pages=%lu first_lba=%lu writes=%lu err=%lu`。无 v203 源码/commit/tag；不可当作可复现源码基线。

### 4.1 v317 基线（来自旧仓 `BASELINE.md`，文件在云主机 `/home/user/mk271/`）

- boot 镜像 `317-avb.img`：`51fb624e9ea1fff0da020941f1bef23db53e58870667cb27c7653bb1426fc0f5`
- kernel：`f395c89ce4d0efef4efe34d3458f96f72c163e119aaa458a02216c0c93335242`
- ADT（`316/adt-nobm.bin`）：`1f74e6af106e01de913e68bf9fe0104ae3cd03720e0c63975a3a98df1bff9278`
- Data seed（`mk271/data-seed.dbr`，73,840 B）：`35605b9567864173f6f521a8d9e75a320efee118f1a39eefff6e1cc8bca49a69`
- trust bundle：`7416ca4f8377146626bb284e2133c76bee6cb4e3ee0af5d648b186235a7323a7`（与 dddqmmx 成功镜像、最新 payload.json、board.toml 一致；allow-list 第二哈希 `8900d6a93d7a59ce1a872a5c081e559f4240a218f97e12d44d22dda46644d68f`）

### 4.2 当前 out 产物（v324 时期构建，2026-12-25 15:21，**不是**干净仓产物）

- `out/rmx1901/ipados-17.7.11-21H461/rmx1901/kernel/kernel.macho`：51,548,160 B，SHA-256 `3079681527e9b7d7f78198307a6d37b66ec1e4d5b1c4fa4d9b0a0d6b80005d6a`
- `payload/payload.img`：58,720,256 B；`payload/payload.json`：906 B
- `userdata/userdata-root.img`：9,457,106,944 B（2026-12-17，未计算哈希）
- 这些文件属于核心仓 out 目录，干净仓构建会写入同一 out 根（按设备/profile 分目录），CB5 构建后必须重新记录哈希，不能把本节哈希当作干净基线产物。

## 5. 干净仓 CB0 校验结果（2026-12-25）

- `./unixnu defconfig rmx1901_defconfig -D /home/user/UniXNU-rmx1901` → rc=0，生成 `out/.../rmx1901/.config`。
- `./unixnu status --json -D …` → rc=0，存 `docs/evidence/cb0-status.json`：配置源顺序 = arch profile → sdm710 soc.toml → ipados profile → 设备 board.toml；`patch_order` 共 **62** 条，末条为设备 `patches/xnu/0001-arm-init-attach-framebuffer-console.patch`；模块来源与 pin 见 JSON。
- `./unixnu tree -D …` → rc=0，组装到 `out/rmx1901/ipados-17.7.11-21H461/rmx1901/tree`，日志 `docs/evidence/cb0-tree.log`。
- `python3 scripts/porting-record.py check --device /home/user/UniXNU-rmx1901` → 13 个 area 全部通过（结果在 CB0 提交说明与终端记录）。
- 干净仓 `board.toml` 与 v323 tag **逐字节一致**：SHA-256 `2ea11c656254255ace1c1cf4f9fc7ef03e7ba42e046527ddd126f59b256a2412`；`package/` 由 `git archive v323-data-reset-baseline package` 取出，不含 v324 的 `rmx1901-spawn-log` 改动。

## 6. v323/v324 参数与后续候选改动（**尚未在干净仓应用**）

- v323（最后已知 Early boot complete）kernel_args 原文：`-v native-ufs-root=1 data-persist=2 data-reset=1 native-psci-reset=1 nointr_consio=1 sheng-smp=1 cpus=8 armcpu-self-ipi=1 armcpu-timer-intid=19 sheng-pmgr=2 sheng-disable-watchdogd=1 sheng-lite=1 offline-apfs-load=1`。
  - `data-reset=1` 是一次性建 Data 店；手机上 v323/v324 已建的持久 Data 仍在，CB5 刷机时再决定是否再做一次确定性重建。
  - `sheng-disable-watchdogd`/`sheng-lite` 对本仓 `BootWatchdogPolicy.c:430/432` 是**死参数**（解析器只认无前缀 `disable-watchdogd`/`lite`）；v323 当时看门狗策略实际未被这些参数使能。
- v324（阴性冻结，不进基线）：去掉 `data-reset`、改为无前缀看门狗参数、新增 `rmx1901-spawn-log=1`（SPAWN exec/exit 探针，仅 v324 BootProgress.c 支持）。
- CB5 复现成功并打 `v325-clean-baseline` tag 后，才把下列作为**单变量候选**逐个评估：① 无前缀看门狗参数对齐解析器；② 去掉一次性 data-reset（若 Data 店保留）；③ 加官方 `boot-progress=2 build-tag=<tag>`（`BootProgress.c:960/965` 等确认支持）；④ 显示/UI trace 另立 CB6，当前核心无 `boot-ui-focus` 实现，禁止加空参数。

## 7. 路径与构建约定

- 本地 CLI 一律从核心仓运行并用绝对 `-D /home/user/UniXNU-rmx1901`；`board.toml [package] unixnu = "../UniXNU"` 只服务 `scripts/package.sh` 的 CI 相对布局，与本机 `/home/user/UniXNU-src` 实际路径不一致，不影响 CLI 构建。
- 干净仓不导入：`.git/`（全新历史）、`.cache/`、`out/`、镜像与 `mk271`、旧仓 `drivers/` 重复拷贝（status 证明 ShengUfs 实际走 git feed）、`uefi/` 残片、`fix/fix2`。
- 外发 GitHub（新仓或旧仓新分支）前必须经用户确认；旧 GitHub 仓 `SevenStar77777/UniXNU-rmx1901` 的 U-Boot/Actions 旧线保留不覆盖。
