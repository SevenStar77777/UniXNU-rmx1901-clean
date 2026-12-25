# Hardware inventory (step 1)

Everything below was read out of this handset's own firmware, not copied from a sibling
board. Source tags:

- **[DTB]** `boot.img` 内嵌的 `builtin.dtb`（ColorOS C.14），372 个节点，`/memory`、`/cpus`、
  `ufshc@1d84000`、`mdss`、`gpio-keys`、`gpio-keys`、`simple-framebuffer` 均为 `okay`。
- **[DTBO]** `dtbo-table` 的 14 个 overlay 条目（`dtb-00..13`）。条目混杂：`dtb-00` 描述的是
  `mdss@1a00000` + `qcom,dsi-phy-28nm-lp`，属于另一代 SoC，**不要**用它的地址。
- **[U-BOOT]** 设备上 U-Boot `md.l` 直接读寄存器（2026-11-26）。
- **[GETVAR]** `fastboot getvar all`。

读取工具：`scripts/parse-vendor-dtb.py`（本仓库），直接解析 FDT blob，不依赖 dtc。

## SoC and boot

| 项 | 值 | 来源 |
| --- | --- | --- |
| SoC | SDM710 (Snapdragon 710)，`qcom,sdm670` 系列描述 | [DTB] `clock-controller@100000` = `qcom,gcc-sdm670`；[GETVAR] `variant: SDM UFS` |
| 总线窗口 | `/soc@0` `ranges` 0x0–0x10_0000_0000（4 GiB 直通） | [DTB] |
| PSCI | `arm,psci-1.0`, `method = "smc"` | [DTB] `/psci` |
| Hypervisor | 存在：`/reserved-memory/hyp-mem@85700000` 6 MiB `no-map` | [DTB] |
| Timer | `arm,armv8-timer`，PPI 1/2/3/0 → **EL1 虚拟定时器 GIC PPI 3 = INTID 19** | [DTB] `/timer` |
| UART | 无可用串口：`printk.disable_uart=1` | 旧设备记录 |
| Bootloader | ABL，`unlocked:yes`，`erase-block-size 0x1000` | [GETVAR] |

## CPUs

8 核 `qcom,kryo360`，reg 0x0/0x100/…/0x700（Affinity1），`cpu-map/cluster0/core0..core7`。

设备的 `/cpus` 用 `#address-cells = 2`，所以它的 reg 写成 `<0x0 0x0>` 两段；共享 dtsi 用
1 个 cell，板级因此写 `reg = <0x0>`。两种写法给 ADT 的值相同（0x000–0x700），保持 dtsi 的
1-cell 形式即可，不需要向厂商写法看齐。

定时器与 PPI 编号同 Apple 侧不同（Apple 用 PPI 27），这是 SoC 层已记录的 INTID 19。

## Memory

| 项 | 值 | 来源 |
| --- | --- | --- |
| `/memory` | `reg = <0x0 0x80000000 0x0 0x7e2c0000>` → 0x8000_0000 起 1.97 GiB | [DTB] |
| 保留区 | hyp 0x85700000、aop 0x85fc0000、cmd-db 0x85fe0000、smem 0x86000000、tz 0x86200000(45 MiB)、camera 0x8ab00000、mpss 0x8b000000(126 MiB)、venus 0x92e00000、wlan-msa 0x93300000、cdsp 0x93400000(30 MiB)、spss 0x97b00000、qseecom 0x9e400000(20 MiB)、mba 0x95200000、adsp 0x95400000(34 MiB)、ipa-fw/gsi、gpu 0x97615000 | [DTB] `/reserved-memory/*` |
| Framebuffer | 保留 0x9c000000 + 0x2300000；`simple-framebuffer` reg 0x9c000000 + 0x9a3f80 `okay` | [DTB] |
| **未定** | XNU 用哪一段：低区 0x8000_0000+0x7E2C_0000（Android 视图）还是高位 0x1_0000_0000+0x7E2C_0000（本仓库旧树用的） | 见下 |

**这是当前第一个必须实测的矛盾。** `builtin.dtb` 的 `/memory` 明确是低区 2 GiB 起的
1.97 GiB；而本仓库上一版板级 DTS 与旧工作用的是 0x1_0000_0000 起的等高窗口，且旧记录里
U-Boot 打印过 `DRAM: 2 GiB`。两者不可能同时是本机唯一的连续可用 RAM：

- 若机器只有 2 GiB 物理 DRAM，高位窗口根本不存在，旧树能进内核说明那块内存在。
- 若机器有 6 GiB，高位窗口存在，但需要确认 ABL 把哪一段交出来。

判定办法：U-Boot 里 `bdinfo` / `md` 探测两段地址，或在 DarwinBoot 前打印交界处的可读性。
在拿到这个结果前，`dram_size` 保持 0x7e2c0000，基址在 DTS 里明确标注为待定。

## Storage (UFS)

| 项 | 值 | 来源 |
| --- | --- | --- |
| Host | `ufshc@1d84000`，`reg` = 0x1d84000 + 0x3000（std）与 0x1d90000 + 0x8000（ice） | [DTB] |
| Compatible | `qcom,sdm845-ufshc`, `qcom,ufshc`, `jedec,ufs-2.0` | [DTB] |
| UFSHCI 版本 | CAP 0x1587031F（32 槽、UTRD 32 B），VER **0x00000210 = 2.1** | [U-BOOT] |
| 中断 | GIC_SPI 265（`interrupts = <0 0x109 4>`） | [DTB] |
| **SMMU** | `iommus = <&apps_smmu 0x100 0xf>`，apps_smmu = `iommu@15000000` | [DTB] |
| PHY | `phy@1d87000`，0x1d87000 + **0x1000**，`qcom,ufs-phy-qmp-v3`，1 lane，`power-domains <&rpmhpd 0x3>` | [DTB] |
| PHY 时钟 | `ref`(XO)、`ref_aux`(gcc 0x86)、`qref`(gcc 0x80) | [DTB] |
| Host 时钟 | core 0x82、bus_aggr 0x2、iface 0x81、core_unipro 0x8b、ref XO、tx_lane0_sync 0x8a、rx_lane0_sync 0x88、ice_core 0x84（GCC phandle 0x2c） | [DTB] |
| Reset | `resets = <&gcc 0xe>`，`reset-gpios` TLMM 0x49/0x96 低有效 | [DTB] |
| 供电 | `vcc-supply`、`vccq2-supply`（PM660 RPMh 稳压器） | [DTB] |
| ICE | `ufsice@1d90000` 0x8000，`qcom,ice` | [DTB]/[DTBO] |
| 逻辑块 | 4096 B；`userdata` LBA 0x163908–0xDEFDFA | 旧设备记录 + [GETVAR] |

注意：`dtb-02` 里的 ufs overlay 是 `status = "disabled"` 的模板，且**没有** `iommus`、
PHY 长度写作 0xe00、时钟 ID 也不同。以 `builtin.dtb` 为准 —— 它是设备实际在用的树。

## Display

| 项 | 值 | 来源 |
| --- | --- | --- |
| MDSS | `display-subsystem@ae00000`，`qcom,sdm670-mdss`，0xae00000 + 0x1000，`iommus <&apps_smmu 0x880 0x8>, <0xc80 0x8>`，SPI 0x53 | [DTB]（`status = disabled`，由 overlay 打开） |
| DSI0 | `dsi@ae94000` 0x400，`qcom,sdm670-dsi-ctrl`，IRQ 4 | [DTB] |
| DSI1 | `dsi@ae96000` 0x400，IRQ 5 | [DTB] |
| DSI PHY | `phy@ae94400`，`qcom,dsi-phy-10nm`，三段 0xae94400/0xae94600/0xae94a00 | [DTB] |
| 面板 | 名称未确定：`builtin.dtb` 里没有 `panel` 节点，overlay 里只找到供电表 | [DTB]/[DTBO] |
| 面板供电 | vddio 1.8 V；lab/ibb 4.6–6.0 V（`dsi_panel_pwr_supply`） | [DTBO] `dtb-03/06/08/12` |
| 分辨率 | 1080x2340（framebuffer 0x9c000000，reserved 0x2300000 = 1080*2340*4 对齐） | [DTB] |

## Input

| 项 | 值 | 来源 |
| --- | --- | --- |
| 按键 | `gpio-keys`：`Volume Up` = TLMM 0x5a / gpio 7 / 低有效 | [DTB] |
| 电源键 | PM8998 `pon@800` → `pwrkey`、`resin`（`okay`） | [DTB] |
| 触控 | 未找到：`builtin.dtb` 无 touch 节点，overlay 扫描为 0。需从 I2C 总线或厂商源码确认 | — |

## GPU

| 项 | 值 | 来源 |
| --- | --- | --- |
| 型号 | **Adreno 615**（`qcom,adreno-615.0`），不是 616 | [DTB] |
| KGSL | `gpu@5000000` 0x40000 + `cx_mem@509e000` 0x10，SPI 0x12c | [DTB] |
| GMU | `gmu@506a000` | [DTB] |
| GPU SMMU | `iommu@5040000`，`qcom,sdm670-smmu-v2` + `qcom,adreno-smmu`，0x10000 | [DTB] |
| ZAP | `gpu@5000000/zap-shader` → reserved `gpu@97615000` 0x2000 | [DTB] |
| OPP | 最高 780 MHz（另有 750/700/650/565/504/430） | [DTB] |

## Power

| 项 | 值 | 来源 |
| --- | --- | --- |
| RPMh | `rsc@179c0000`：clock-controller(`qcom,sdm670-rpmh-clk`)、power-controller(`qcom,sdm670-rpmhpd`)、regulators(`qcom,pm660-rpmh-regulators`，S1–S3 + L1–L19) | [DTB] |
| SPMI | `spmi@c440000`，`pmic@0` = PM8998 家族（`pm8998-pon`、`pm8941-rtc`） | [DTB] |
| TLMM | `pinctrl@3400000` | [DTB] |
| SCM | `qcom,scm-sdm670` | [DTB] |

## Network

`builtin.dtb` 无 `wcn*` 节点，但存在 `wlan-msa@93300000` 保留区（WLAN 固件内存），说明
WLAN 存在且由 overlay 描述。型号待定（SDM710 平台常见 WCN3990）。

## Not covered here

- 主板分区的完整表：见 `fastboot getvar all` 的 `partition-type/size` 段。
- 面板型号、触控型号、WLAN 型号：各自阶段再从 overlay / 厂商源码确认。
- 6 GiB 与 2 GiB 的内存归属：见上文 Memory 的待定项。