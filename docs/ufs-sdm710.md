# UFS on SDM710：把 ShengUfs 移植过来需要改什么

结论先行：**要改的东西只有三处**——一张 GCC 分支寄存器表（9 个偏移）、SMMU 的 stream id（0x60 → 0x100）、
SMMU 映射窗口（0xd0000 → 0x80000）。控制器基址、GCC 基址、GDSCR 寄存器、SMMU 基址全都与 SM8550 一致，
而且**这个驱动根本不碰 PHY**，所以之前担心的 `0x1d87000 + 0x1000` 与 SM8550 `0x1d80000 + 0x2000` 的差异是个不存在的坑。

依据：`Project-Silicium/ShengUfs` @ `8f7ea0f`（4671 行、16 个文件）与 Linux 主线
`drivers/clk/qcom/gcc-sdm845.c`、`include/dt-bindings/clock/qcom,gcc-sdm845.h`。

## 一、驱动是怎么组织的

| 文件 | 作用 | 与本板的关系 |
| --- | --- | --- |
| `GccUfs.h` | 唯一的常量头：GCC 基址、UFS 主控基址、9 个分支使能偏移、GDSCR | **全部要改的常量都在这里** |
| `NativeUfs.cpp` | 传输层：UTRD/PRDT、doorbell、混合轮询、零拷贝 DMA、初始化与接管 | 只改 stream id 和 SMMU 窗口三处字面量 |
| `SmmuTakeover.h` / `SmmuPlan` | S2CR/SMR 写入、context bank 接管、48 位 PASIZE/SEP | 逻辑通用，stream 由调用方传入 |
| `RootLayout.h` / `RootPublication.h` | 从 GPT 读窗口、发布 root IOMedia | 通用，不含任何板级常量（LBA 从 payload 布局来） |
| `RootCommands.h` / `CompletionWait.h` / `TransferPoll.h` | 命令槽位与完成路径 | 通用 |
| `VerifiedTableCache.h` | sheng 的持久化策略 | sheng 专用，本板可以先不用 |

初始化策略是"接管固件已经拉起来的链路"（adopt firmware state），不重写 PHY/复位/电源。这一点对本板尤其合适：
Mu 的厂商 `UFSDxe` 在固件阶段已经把 `ufshc@1d84000` 起来并读过 boot 分区，交接给 XNU 时链路是活的。

## 二、常量对照表

本板的 UFS 属于 SDM845/670 GCC 里的 **UFS_PHY** 一族（不是 `ufs_card` 一族）——用本机
`builtin.dtb` 的 clock id 对 `qcom,gcc-sdm845.h` 反查即可确认：`0x82=GCC_UFS_PHY_AXI_CLK`、
`0x81=GCC_UFS_PHY_AHB_CLK`、`0x8b=GCC_UFS_PHY_UNIPRO_CORE_CLK`、`0x84=GCC_UFS_PHY_ICE_CORE_CLK`、
`0x88/0x8a=RX/TX_SYMBOL_0`、`0x80=GCC_UFS_MEM_CLKREF_CLK`、`0x2=GCC_AGGRE_UFS_PHY_AXI_CLK`。

| 用途 | ShengUfs 现值（SM8550） | 本板（SDM710） | 来源 |
| --- | --- | --- | --- |
| GCC 基址 | `0x00100000` | `0x00100000` | 相同，不改 |
| UFS 主控 | `0x01d84000` / `0x3000` | `0x01d84000` / `0x3000` | 相同，不改 |
| UFS PHY GDSCR | `0x77004` | `0x77004` | `ufs_phy_gdsc.gdscr`，相同 |
| phy_axi（core） | `0x77018` | **`0x7700c`** | `gcc_ufs_phy_axi_clk` |
| phy_ahb（iface） | `0x77024` | **`0x77010`** | `gcc_ufs_phy_ahb_clk` |
| tx_symbol_0 | `0x77028` | **`0x77014`** | `gcc_ufs_phy_tx_symbol_0_clk` |
| rx_symbol_0 | `0x7702c` | **`0x77018`** | `gcc_ufs_phy_rx_symbol_0_clk` |
| unipro_core | `0x77068` | **`0x77054`** | `gcc_ufs_phy_unipro_core_clk` |
| ice_core | `0x77074` | **`0x77058`** | `gcc_ufs_phy_ice_core_clk` |
| phy_aux | `0x770b0` | **`0x7708c`** | `gcc_ufs_phy_phy_aux_clk` |
| rx_symbol_1 | `0x770cc` | **`0x770a8`** | `gcc_ufs_phy_rx_symbol_1_clk` |
| aggre_ufs_phy_axi | `0x770e4` | **`0x82024`** | `gcc_aggre_ufs_phy_axi_clk` |
| mem clkref | `GCC_UFS_MEM_PHY_GDSCR 0x9e000` | **`0x8c000`** | `gcc_ufs_mem_clkref_clk` |
| apps-SMMU 基址 | `0x15000000` | `0x15000000` | 相同，不改 |
| apps-SMMU 窗口 | `0xd0000` | **`0x80000`** | `iommu@15000000` 的 reg |
| UFS stream id | `0x60` | **`0x100`（mask `0xf`）** | `iommus = <&apps_smmu 0x100 0xf>` |

注意 `aggre` 那一行跨了寄存器区间（0x77xxx → 0x82xxx），不是简单平移；`rx_symbol_0` 在新布局里
正好落在 SM8550 `phy_axi` 的位置，这类"错位重合"是最容易写错的地方，务必按表逐个抄，不要按规律推。

## 三、改法：已实现，补丁在 `patches/shengufs/0001-per-soc-constants.patch`

对 `ShengUfs@8f7ea0f` 只做了三件事，净增 91 行、删 33 行：

1. 新增 `UfsSocConstants.h`：一个 SoC 一个 `#if` 块，块里只有字面量，没有任何推导。
   `-DUFS_SOC_SDM670` 选本板，无选择器时走 SM8550 原值（上游行为不变）。
2. `GccUfs.h` 的常量块整体换成 `#include "UfsSocConstants.h"`，宏名一个不变，所以 `NativeUfs.cpp` 里
   8 处 `read32 (gcc, GCC_UFS_PHY_* - 0x77000)` 只要把页基改成 `GCC_UFS_PAGE` 即可。
3. `NativeUfs.cpp` 里 7 个板级字面量改为常量：两处 `mapPhys (GCC_BASE + 0x77000/0x9e000, …)`、
   三处 `0x15000000ULL` + `0xd0000`、两处 `0xd0000` 边界判断、两处 `smmuBypassStream (0x60, …)`。

`VerifiedTableCache.h` 的 sheng 持久化策略故意不接：本板第一阶段只需要只读路径。

验证过的部分：`clang -E` 展开两套块，SDM670 得到本表全部数值；不带选择器时逐个比对仍是
`0x77018/0x77024/0x77028/0x7702c/0x77068/0x77074/0x770b0/0x770cc/0x770e4/0x9e000/0xd0000/0x60`，
即这次改造对上游是行为保持的。

## 三之二、接线：定义怎么走到编译器

先查了一圈"板级能不能直接给驱动加编译标志"，结论是**不能**：

- `[kernel]` 在官方字段表里只有 `defconfig` 和 `archives`，`extra_args` 属于 `[kernel.prelink]`，不是驱动编译。
- 驱动产物由 `scripts/build-arm-driver.py <组件>` 编，命令行是"XNU 的 ABI 记录 `IOPlatformExpert.cpo.json` 的
  arguments + 脚本里按组件硬编码的 `-I`/`-D`"拼出来的。`NativeUfs` 那一段固定追加
  `-DNATIVE_VERIFIED_BLOCK=1`、`-DNATIVE_VERIFIED_BLOCK_MULTI_POLICY=1`、`-mgeneral-regs-only`，**没有板级入口**。

所以选择了走 `CONFIG_XNU_*` → `XNU_*` 这条现成的板级通道（`scripts/unixnu/kernel.py: xnu_env()`，
defconfig 里 `CONFIG_XNU_<NAME>` 会变成内核脚本的 `XNU_<NAME>` 环境变量），补上最后三行：

1. `configs/rmx1901_defconfig`：`CONFIG_XNU_UFS_SOC="SDM670"`。
2. `scripts/build-arm-driver.py`：读 `XNU_UFS_SOC`，仅对 `ShengUfs` 追加 `-DUFS_SOC_<SOC>=1`；
   变量为空时一条定义都不加，等于上游行为。
3. 记录成 `patches/unixnu/0001-driver-soc-define.patch`（1,008 字节，三个 hunk 之外只是多一行 `import os`）。

验证（在隔离目录里跑真脚本，不碰构建树）：

```
XNU_UFS_SOC=SDM670 python3 scripts/build-arm-driver.py ShengUfs
→ compile-command.json: ['-DNATIVE_VERIFIED_BLOCK=1', '-DNATIVE_VERIFIED_BLOCK_MULTI_POLICY=1', '-DUFS_SOC_SDM670=1']
不带该变量 → 没有任何 UFS_SOC 定义
```

预处理对照同样是双向的：`-DUFS_SOC_SDM670` 下 `GCC_UFS_PHY_GDSCR` 得 `0x77004`、
`GCC_UFS_MEM_PHY_PAGE` 得 `0x8c000`；不带选择器得 `0x9e000`。

还剩两件事，属于"既然存储必须做好"要一起解决的：

- `CONFIG_XNU_NATIVE_UFS` 仍是 `n`。下一次内核构建把它打开，才算真的把这套参数编进去。
- 这个工具补丁是改本机 UniXNU 树（`7b12379`）得来的，设备仓库只记录、不在构建时自动应用；
  要长期可复现，得把它提回 `UniXNU/UniXNU`（一个 `[kernel]` 或 `[component.*]` 字段更合适），
  或者等 `ShengUfs` 上游接受"运行时按 SoC 选表"的写法。

## 四、还没法在离线阶段确认的事

- ~~本机 UFSHCI 2.1 与驱动的 `CAP/VER` 处理要复查~~ —— **已复查，不用改**，结论见下：
  - 驱动不拿 `CAP` 决定行为：`inspect()` 只把 `cap/ver/is/hcs/hce/utrlba` 打进 panic 文本（`NativeUfs.cpp:214-219`，
    寄存器偏移 `0x00/0x08/0x20/0x30/0x34/0x50` 正是 UFSHCI 标准布局，与本板 `VER 0x00000210` 一致）。
  - 传输层是写死的 2.x 形态：UTRD 32 字节（`zero32(utrd, 32)`，字段落在 `+0/+8/+16/+20/+24/+28`）、
    `kSlots = 32`、门铃 `write32(hc, 0x58, 1)`、屏蔽中断 + 轮询完成。本板 `CAP = 0x1587031F` 的低 5 位 `0x1F`
    即 NUTRS = 32 槽，与 `kSlots` 完全对上；反而比 SM8550（UFS 4.0）更贴合。
  - 因此这一项的不确定性换成了另一件事：**ABL 留下的 `UTRLBA`（0x50/0x54）是否有效、请求列表能否被干净替换**。
    驱动会先读它们再换表，真机第一次启动看 `inspect` 打印的 `utrlba` 是否为 0 即可判断。
- 链路速率/档位：SM8550 参考板是 HS-G5 双 lane FAST。本机 DTB 只有 `freq-table-hz`，实际档位要在真机上用
  `DME_GET` 读（`PA_TxGear`/`PA_RxGear`/`PA_HSSeries`/`PA_PWRMode`），不能从 DTS 推。
- SMMU 的 context bank 占用：本板 display（`dpu-scanout`）和 WiFi 也会用 apps-SMMU，接管前要确认哪些 bank 已被固件占用。
