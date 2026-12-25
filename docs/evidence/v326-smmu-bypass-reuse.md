# v326 — SMMU bypass 组直接复用（唯一变量）

日期：2026-12-25 22:33（VM 本地）
设备仓：`/home/user/UniXNU-rmx1901`（干净基线）
核心仓：`/home/user/UniXNU-src`（HEAD `78ad63bb09ac0aed020d8d6549315c8a68828754`）
对应补丁：`patches/shengufs/0002-smmu-bypass-reuse.patch`

## 本版唯一变量

在 v325（ShengUfs SDM670 常量块启用）基础上，`SmmuTakeover.h` 接受固件已经留在
**TYPE=1 bypass** 状态的 masked stream group：

- 本机/参考厂商 DTB 的 storage stream 为 `<&apps_smmu 0x100 0xf>`，ABL 可能已把覆盖
  32 个 stream 的 group 置为 `SMR 0x001f0100` / `S2CR 1`（TYPE=1）。
- 发现 `(s2cr & 3) == 1` 时直接 `reuse = true; bypassed = true`，不再检查 `mask`，
  `configureUfsSmmu()` 遇到 `bypassed` 直接返回成功，**不写任何寄存器**。
- 与 v325 相同，未改 `board.toml` 的 kernel args；构建树补丁仍由
  `scripts/apply-build-tree-patches.sh` 注入（`patches/shengufs/0002` 与
  `patches/unixnu/0003`）。

## 构建产物

- `kernel/kernel.macho`：51,576,832 B
  - sha256 `539befb1a3dbafccc3fccc45843ad74cdc68bd79e95f4e3fa5a3568ef85d1af0`
  - 构建日志 `/home/user/cb5-kernel.log` 末行 `RC=0 2026-12-25T22:30:51+08:00`
- `payload/payload.img`：58,720,256 B
  - sha256 `1bac984794c29bf82cff7877cdf1c44a2544e46e6c755c9c75b1c573a7c2723a`
  - payload metadata：`kernel_sha256` 同上，`kernel_args` 与 v323/v325 相同，
    `trust_cache_sha256=7416ca4f8377146626bb284e2133c76bee6cb4e3ee0af5d648b186235a7323a`，
    `data_ramdisk_sha256=35605b9567864173f6f521a8d9e75a320efee118f1a39eefff6e1cc8bca49a69`
  - 构建日志 `/home/user/cb5-payload.log` 末行 `RC=0 2026-12-25T22:32:14+08:00`
- `326-raw.img`：64,376,832 B
- `326-avb.img`：67,108,864 B
  - sha256 `2735fe388464f0be2a7b683964538b859d0e310dd7057bdb2240e2aa8fbcee3c`
- 打包 preflight：`PREFLIGHT=0`（日志 `/home/user/cb5-kernel.log`）

## 待真机确认

1. ABL 留下的 masked bypass group 是否确实触发 `bypassed=true`，且 UFS DMA 是否正常。
2. UFS 第一条 block 读 / 根卷发布是否推进。
3. `data-reset=1` 的一次性 Data 重建后下一次刷机需去掉；DRAM 窗口 `0x7e2c0000` 仍未实测。
