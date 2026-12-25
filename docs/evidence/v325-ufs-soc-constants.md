# v325 — ShengUfs SDM670 常量块进构建（唯一变量）

日期：2026-12-25 22:14（VM 本地）
设备仓：`/home/user/UniXNU-rmx1901`（干净基线，v323 起点）
核心仓：`/home/user/UniXNU-src`（HEAD，含 `patches/unixnu/0001` hook）

## 本版唯一变量

ShengUfs 的 **per-SoC 常量块** 从"只在补丁目录里躺着"变成真正参与编译：

| 项 | 值 | 依据 |
| --- | --- | --- |
| 选择器 | `-DUFS_SOC_SDM670=1` | `patches/shengufs/0001-per-soc-constants.patch`；`components.toml` 的 ShengUfs recipe |
| AXI / AHB | `0x7700c` / `0x77010` | 同上；与 keyfan/UniXNU-enchilada-bringup 独立互证 |
| TX0 / RX0 / UNIPRO / ICE | `0x77014` / `0x77018` / `0x77054` / `0x77058` | 同上 |
| AUX / RX1 | `0x7708c` / `0x770a8` | 同上 |
| 聚合寄存器 | `0x82024` | 同上（SM8550 原值为 `0x9e000`） |
| MEMPHY | `0x8c000` | 同上 |
| **SMMU 窗口** | **`0x80000`** | 同上（SM8550 原值 `0xd0000`） |
| **SMMU stream** | **`0x100` / mask `0xf`** | 本机厂商 DTB `iommus = <&apps_smmu 0x100 0xf>`；enchilada `porting.toml` 明确"stream 不能跨 SoC 抄：sheng 用 0x60，SDM845 用 0x100" |

编译期证据：`out/.../tree/build/sheng-ufs/compile-command.json` 含 `-DUFS_SOC_SDM670=1`；
`libShengUfs.a` 634,280 B / `NativeUfs.o` 627,840 B（21:52）。不带选择器时该头文件回落 SM8550 原值。

## 为了让驱动能编译通过而加的第二处改动（不改代码语义）

`patches/unixnu/0003-driver-warning-parity.patch`：driver recipe 追加
`-Wno-missing-designated-field-initializers`。
依据：XNU 自己的编译参数（`IOPlatformExpert.cpo.json`）里同一个 flag 出现两次；
ShengUfs 的 12 个 `kalloc_type_view` 初始化器因此不再因 `-Werror` 中断。

另需一个板级 archive 才能链接：
`kits/rmx1901/PowerHooks.c` + `scripts/build-rmx1901-power-hooks.sh` →
`libRmx1901PowerHooks.a`（696 B，只定义 `arm64_platform_sleep_hook`）。
原因是核心里 `drivers/ArmCpu` 以 `weak_import` 引用它，静态链接不满足；而
`build/native-storage-base/StoragePlatformHooks.o` 不能整包 force_load（会与
`libBootProgress.a` 的 `_boot_progress_poll` 重复定义）。

## 内核

- `kernel/kernel.macho` 51,576,832 B，2026-12-25 21:53
- sha256 `458e313097c65943a022f1473305bd5e89e6d92a3e53f2b44d3dadbe2c97a990`
- `_arm64_platform_sleep_hook` / `_boot_progress_poll` 均在符号表
- preflight `通过，可以打包刷机`（RC=0）

## payload / boot

- `payload.img` 58,720,256 B（56 MiB），sha256 `6bb7910ddd21032beedc8b923b9e2922a890df16aaa0a2e98178be5e302ac16b`
- 组装：`v202-raw.img` 的 FAT 窗口（offset 5,656,576 / len 58,720,256）整体替换为新 payload，
  其余 boot 头与 UEFI 区域逐字节不变
- AVB 签名：`sign_boot.py` 走同一把 `avb-test-key.pem`、同一 `stock-boot.img` 模板、
  同一 `v269-avb-ref.img` 公钥 blob（`sig=True dig=True`）
- `325-avb.img` 67,108,864 B（64 MiB），sha256 `922d2fa453442b33a06cff7b6817ec7b6e421b6921713470c735168ac7992de3`

## 与 v324 镜像的 arg 差异（必须知道）

新 payload 的 `unixnu.toml` 来自干净基线 `board.toml`，与 v324 出厂镜像有三处不同：

| 项 | v324 刷入的 | v325 |
| --- | --- | --- |
| `data-reset` | 无（仅 `data-persist=2`） | `data-reset=1`（一次性重建，之后需去掉） |
| watchdogd / lite | `disable-watchdogd=1 lite=1` | `sheng-disable-watchdogd=1 sheng-lite=1` |
| 额外 | `rmx1901-spawn-log=1` | 无 |

这套 arg 字符串与 v323（真机已到 Early boot complete）一致。核心 HEAD 的 `drivers/` 与
`kits/` 里没有 ShengPmgr 组件，因此 `sheng-pmgr` / `sheng-disable-watchdogd` / `sheng-lite` /
`sheng-smp` / `armcpu-timer-intid` 在本构建里都是不被解析的死参数（与 v323 同状态）；
`drivers/ArmCpu` 只解析 `smp`、`armcpu-self-ipi`、`armcpu-spi-ipi`、`smp-gic`。

## 待真机确认

1. 新常量块是否让 UFS 走通（`native-ufs-root=1` 之后第一条 block 读是否成功）。
2. `data-reset=1` 生效后 /private/var 的首次重建是否正常；下一次刷机应去掉它。
3. DRAM 窗口 `0x7e2c0000` 仍沿用旧值，未实测。
