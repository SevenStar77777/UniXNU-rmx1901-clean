# v324 工作记录：启动参数对齐 + sirius SPAWN exec/exit 日志

日期：2026-12-25
分支：`v324-args-spawnlog`（基于 `e0b74d7` v323）

## 本版唯一行为假设

- **假设**：v323 的 `sheng-disable-watchdogd=1` / `sheng-lite=1` 没有被当前的 `package/BootWatchdogPolicy.c`
  解析（该文件与 alioth 逐字节一致，只认 `disable-watchdogd`、`lite`、`setup`、`data-reset`），
  所以 watchdog 仍在超时后杀掉 launchd/触发 panic；改成它真正解析的参数名，并在同一版移除
  `data-reset=1`（保留 v323 已建立的 Data 持久 store）后，`watchdogd` 超时循环应消失，
  launchd 能继续运行。
- **观测判据**：屏幕/日志出现 `SPAWN ... exec <pid> <name>` / `SPAWN ... exit <pid> <name> status=... ns=... code=...`
  行；其中 `SpringBoard` 是否被成功 exec、是否在 watchdog 超时前 exit，用来区分链 A 与链 B。
  本版同时验证去掉 `data-reset=1` 后 `NativeRamBlock` 不再走“新建 store”，Data 卷仍以既有 store 挂载。

## 参考依据（只读核对原文）

1. **BootWatchdogPolicy 参数名**：
   - 本仓库 `package/BootWatchdogPolicy.c` 与 `/tmp/cmp/alioth/package/BootWatchdogPolicy.c` 逐字节一致。
   - 其 `sheng_boot_watchdog_policy()` 调用 `PE_parse_boot_argn("disable-watchdogd",...)`、
     `PE_parse_boot_argn("lite",...)`、`PE_parse_boot_argn("setup",...)`、
     `PE_parse_boot_argn("data-reset",...)`。
   - 全构建树 grep `sheng-disable-watchdogd`、`sheng-lite` 无解析者；sirius 的 `sheng-*` 前缀来自它自己的
     `package/BootWatchdogPolicy.c`，不能套用到我们的 alioth 版本。
   - `data-reset=1` 注释（alioth）：`1 = erase Data, Setup stays skipped`；dizi 只在首次启动使用，
     后续稳态不带，否则每次重启会清空 Data 卷。

2. **SPAWN 日志（不是自研探针）**：
   - `/tmp/cmp/sirius/package/BootProgress.c:716-735`（HuajiFruit/UniXNU-sirius `ac0c900`）：
     ```c
     // sirius-spawn-log=1: one console line per exec and per exit, with the second
     static int spawn_log=-1;
     static int spawn_logging(void) {
       if(spawn_log<0){int v=0;PE_parse_boot_argn("sirius-spawn-log",&v,sizeof v);spawn_log=(v==1);}
       return spawn_log;
     }
     ```
     `boot_progress_process_stage()` 在 `text == "exec process signature accepted"` 时打印
     `SPAWN %us exec %d %.24s\n`；`boot_progress_exit()` 打印
     `SPAWN %us exit %d %.24s status=%x ns=%u code=%llx\n`。
   - 本仓库 `package/BootProgress.c` 是 alioth 版本，原本没有此开关；本版逐行照搬上述逻辑，
     仅把 boot-arg 名改为 `rmx1901-spawn-log`，并把两处纯展示打印放到 `enabled` 判断之前，
     以适配我们当前 `-v` 屏幕控制台、`BootProgress` 面板未启用（未传 `boot-progress=`）的状态。
   - 不动 `kern_exec.c` / `kern_fork.c` / watchdog 路径，不改变控制流。

3. **为什么本版不传 `aks=1`**：
   - `package/BootProgressStubs.c:399-414` 中 `AppleKeyStoreState` 的板级回调是 weak 空实现，
     `native_aks_state_enabled()` 恒返回 0；`drivers/AppleKeyStoreState/NativeKeyStoreEvents.cpp:292`
     因此在没有 `KeyStoreProbe` 时直接返回 `kIOReturnNotReady`。
   - dizi / alioth 实际通过 `build-keystore-probe.py` 链接 `package/KeyStoreProbe.cpp`，并同时传
     `aks=1` + `offline-key-events=1`；sirius 传 `offline-key-events=1` + `sheng-aks=1`。
   - 本仓库 archives 中没有 KeyStoreProbe，故把 `aks=1` 留到单独一版（补 KeyStoreProbe 编译/链接）再做，
     避免在 v324 加入无效参数。

4. **保留 `-v` 的原因**：
   - dizi `board.toml:134` 记录 `-v` 会让 DarwinBoot 进入 console text mode、`isMainDisplay()` 为 false，
     backboardd 不会 present；但这是显示链路阶段的问题。v324 仍靠 `-v` 把 SPAWN/AMFI/watchdog 行输出到屏幕，
     显示链路版本再按 dizi 改为去掉 `-v` / 使用 `boot-progress=2`。

## 改动清单

- `board.toml` kernel_args：
  - `sheng-disable-watchdogd=1` → `disable-watchdogd=1`
  - `sheng-lite=1` → `lite=1`
  - 移除 `data-reset=1`
  - 新增 `rmx1901-spawn-log=1`
  - 其余参数保持不变（`-v`、`native-ufs-root=1`、`data-persist=2`、`native-psci-reset=1`、
    `nointr_consio=1`、`sheng-smp=1`、`cpus=8`、`armcpu-self-ipi=1`、`armcpu-timer-intid=19`、
    `sheng-pmgr=2`、`offline-apfs-load=1`）
- `package/BootProgress.c`：照搬 sirius `ac0c900` 的 `spawn_log` / `spawn_logging` 与两条 `SPAWN` printf。

## 构建与校验（2026-12-25）

- 内核构建：`python3 /home/user/UniXNU-src/unixnu build kernel -D .`，输出 `/tmp/v324-kernel-build.out`，
  结果 `RC=0`，23 个 `== kernel:` 阶段。
- 内核 `kernel/kernel.macho`：`3079681527e9b7d7f78198307a6d37b66ec1e4d5b1c4fa4d9b0a0d6b80005d6a`
  - 字符串核对：`SPAWN %us exec %d %.24s`、`SPAWN %us exit %d %.24s status=%x ns=%u code=%llx`、
    `rmx1901-spawn-log` 均在产物中。
- payload 构建：`unixnu build payload`，输出 `/tmp/v324-payload-build.out`，结果 `RC=0`。
  - `payload/payload.img`：56 MiB，SHA-256 `6c9fa970c1e38467c17b804e7ee2318dce67766de7d673e8370aafc451c53d59`
  - `kernel.macho` SHA-256：`3079681527e9b7d7f78198307a6d37b66ec1e4d5b1c4fa4d9b0a0d6b80005d6a`
  - `kernel.macho.adt` SHA-256：`8883d2cbe6b0972d37fa33c73e4b3f87132887d6d9916279eb0d54052cfb1b0e`
  - `kernel.macho.trustcache`：`7416ca4f...a3a7`（未变）；`scratch-data.img` seed：`35605b95...a69`（未变）
  - `unixnu.toml` args：`-v native-ufs-root=1 data-persist=2 native-psci-reset=1 nointr_consio=1 sheng-smp=1 cpus=8 armcpu-self-ipi=1 armcpu-timer-intid=19 sheng-pmgr=2 disable-watchdogd=1 lite=1 offline-apfs-load=1 rmx1901-spawn-log=1`
- 镜像：由 `317-raw.img` 复制后仅覆盖 FAT 区 `[5656576 : 5656576+58720256]` 为 v324 payload，校验区外逐字节一致。
  - `/home/user/mk271/324-raw.img`：64,376,832 B，SHA-256 `6b7898f4a412d598255796d57e065025c9d98de695e0645e3541c81d0756de47`
  - `/home/user/mk271/324-avb.img`：67,108,864 B，SHA-256 `56a5e0af73844f2a7ed653daf8a5e32ecb9cc600f4ddc3d65439dd7315cad907`
  - `sign_boot.py`：`content=0x3d65000 sig=True dig=True`
- 状态：已构建并完成离线校验；已由用户手动刷入真机测试。

## 真机结果（2026-12-25，v324 实拍）

- 屏幕一：`https://aka.doubaocdn.com/s/VvXn3eYu2q`；
  屏幕二：`https://aka.doubaocdn.com/s/s6IUmrIXB2`
- 观察：
  - 仍能看到 `load_init_program`、`shared_region ... failed`、launchd boot tasks 跑完并打印
    `Early boot complete. Continuing system boot.`。
  - **没有看到任何 `SPAWN ... exec` / `SPAWN ... exit` 行**（sirius 日志开关没有产生输出）。
  - **没有看到 `sheng bring-up watchdogd launch policy: ...` 行**。
  - 末尾仍出现 `pid 108 (watchdogd)` 的 `EXC_RESOURCE` 退出，以及
    `userspace watchdog timeout: no successful checkins from com.apple.springboard`。
- 结论：本版**未达到判据**。`disable-watchdogd=1` / `lite=1` 未表现为生效；`rmx1901-spawn-log=1`
  也未在屏幕产生日志。需要先查清（只读、离线）是参数未到达策略/日志函数，还是执行路径没有经过
  这些函数，再决定下一版；不能把本次结果记作“参数已对齐”。

## 真机测试判据

- 看到 `SPAWN ... exec ... SpringBoard` 且超时前没有其 exit 行 → 链 A（已起但未 checkin）；
- 看到 `SpringBoard` 的 exit 行（带 `status/ns/code`）或 xpcproxy exit / AMFI 拒绝、没有成功 exec → 链 B；
- 超时循环是否消失、Data 持久 store 是否仍被识别（`header 1 ... kept` 或既有 store 挂载，而不是重置）。