# UniXNU-rmx1901

UniXNU format 2 device repository for the **realme X (RMX1901)**, Qualcomm SDM710
(Snapdragon 710, Kryo 360: 2x Cortex-A75 + 6x Cortex-A55, Adreno 616).

UniXNU runs iOS userland through Apple's XNU on this non-Apple arm64 device: the vendor
ABL starts a UEFI environment, UniXNU loads its drivers and the device tree, DarwinBoot
enters the patched XNU kernel and the iPadOS 17.7.11 (21H461) arm64 profile supplies the
Apple side.

## Status

| Area | Status |
| --- | --- |
| Configuration | implemented - four profiles resolve, 13 record areas checked |
| Firmware and boot | planned - ABL behaviour and partition choice to be measured |
| CPU and interrupts | planned |
| Memory and DMA | planned - DRAM window to be re-measured |
| Storage and root | planned - UFS |
| Display, input, GPU, network, audio, power | planned |
| Image assembly | planned |
| Diagnostics | planned |

The tree is deliberately the first-console configuration (`ArmDTPlatform`, `ArmCpu`,
`XnuPrelink`, `DarwinBoot`); every later stage adds one component and one record area.
`porting.toml` is the authoritative record.

## Layout

```
board.toml                  format 2 board description (SoC source, OS profile, components)
feeds.toml                  pins 57UU/UniXNU-sdm710-common
configs/rmx1901_defconfig   first-console kernel configuration
dts/rmx1901.dts             memory window, eight cores, includes soc:dts/sdm710.dtsi
porting.toml                device record (per-area inputs, findings, evidence)
patches/xnu/series          board XNU patches in application order (empty for now)
package/                    board kit sources (empty until a board service exists)
proprietary-files.txt       firmware inputs, path | source | SHA-256 | consumer
scripts/package.sh          packaging entry point (identical in every device repository)
unixnu.lock                 resolved source revisions written by unixnu fetch
```

## Build

From a UniXNU checkout, with this repository as `../UniXNU-rmx1901`:

```sh
./unixnu defconfig rmx1901_defconfig -D ../UniXNU-rmx1901
./unixnu fetch -D ../UniXNU-rmx1901
./unixnu status --json -D ../UniXNU-rmx1901
./unixnu tree -D ../UniXNU-rmx1901
python3 scripts/porting-record.py check --device ../UniXNU-rmx1901
```

The kernel step needs either the Linux toolchain of `scripts/linux/setup-toolchain.py` or
the macOS runner workflow. `scripts/package.sh --check --os ipados-17.7.11-21H461` runs
every check before building.

## References

- [Port a device](https://unixnu.com/porting/) - the eight steps this repository follows
- [Device repository](https://unixnu.com/porting/device-repository) - field reference
- [UFS porting](https://unixnu.com/porting/ufs) - storage stage for this board
- [Bring-up order](https://unixnu.com/porting/bring-up), [log capture](https://unixnu.com/porting/log-capture)
- Shared SoC layer: [57UU/UniXNU-sdm710-common](https://github.com/57UU/UniXNU-sdm710-common)
- Same SoC family, device-verified to the kernel console: [AppleCampus/UniXNU-rmx1971](https://github.com/AppleCampus/UniXNU-rmx1971)