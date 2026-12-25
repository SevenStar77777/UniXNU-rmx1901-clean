# UniXNU-rmx1901

Clean device repository for porting **realme X (RMX1901, Qualcomm SDM710)** to UniXNU with the **iPadOS 17.7.11 (21H461) / iPad7,1** profile, following the official [Port a device](https://unixnu.com/porting/) documentation and the official format-2 device template.

This repository is a **v325 clean baseline** curated from the old `v323-data-reset-baseline` tag. The previous `SevenStar77777/UniXNU-rmx1901` repository belongs to the older UEFI/U-Boot bring-up line and is kept separately; this clean repository does not reuse its `drivers/`, `uefi/`, `fix/`, images or build caches.

## Device

| Item | Value |
| --- | --- |
| Device | realme X (RMX1901) |
| SoC | Qualcomm SDM710 (2x Cortex-A75 + 6x Cortex-A55) |
| Target profile | `ipados-17.7.11-21H461` (iPad7,1, arm64) |
| Long-term identity goal | iPhone X (iPhone10,3), iOS 16.7.16 |
| Boot partition | 64 MiB, non-A/B |

## Repository layout

- `board.toml`, `porting.toml`, `feeds.toml`, `unixnu.lock` — format-2 board descriptor, porting record, source pins and lock file.
- `configs/`, `dts/`, `boot/` — rmx1901 defconfig, device tree and boot configuration.
- `package/`, `patches/`, `kits/` — board packaging, XNU/ShengUfs/UniXNU patch series and the local PowerHooks kit.
- `scripts/` — official `package.sh` plus device-local patch/build helpers used by the clean baseline.
- `docs/ANCHOR.md` — CB-A anchor: device/core/firmware revisions, artifact hashes and provenance boundaries.
- `docs/evidence/` — CB0 check output and versioned build/verification records.
- `docs/hardware-inventory.md`, `docs/ufs-sdm710.md` — hardware facts and UFS/SDM710 porting notes.
- `docs/legacy/` — archived v324 porting record and historical notes for provenance only.

## Current status

- **CB0 configuration check passed** against `UniXNU-src` `78ad63bb09ac0aed020d8d6549315c8a68828754`: `defconfig`, `status --json`, `tree` and `porting-record.py check` (13 structured areas) all succeeded.
- **Clean baseline builds produced**: v325 (ShengUfs SDM670 constants enabled) and v326 (SMMU bypass reuse); see `docs/evidence/v325-ufs-soc-constants.md` and `docs/evidence/v326-smmu-bypass-reuse.md` for artifact hashes and pending handset checks.
- **Device verification boundary**: the clean repository has not yet re-run the old v323/v324 handset boot on the clean build; v323 reached `Early boot complete. Continuing system boot.` and then hit the SpringBoard watchdog check-in timeout. Do not treat old v317/v323 results as newly verified by this repository.
- Display/UI and the remaining userland bring-up are still open. The rmx1901 kernel command line is kept byte-for-byte aligned with the v323 baseline.

## Official checks and publication

```sh
# from a UniXNU checkout, with this repository at ../UniXNU-rmx1901
./unixnu defconfig rmx1901_defconfig -D ../UniXNU-rmx1901
./unixnu fetch -D ../UniXNU-rmx1901
./unixnu status --json -D ../UniXNU-rmx1901
./unixnu tree -D ../UniXNU-rmx1901
python3 scripts/porting-record.py check --device ../UniXNU-rmx1901
```

`board.toml` has `example = false`. Extracted firmware, seeds, trust-cache bundles and local toolchain paths stay outside the repository; `unixnu.lock` is committed.

- [Port a device](https://unixnu.com/porting/)
- [Device repository](https://unixnu.com/porting/device-repository)
- [Porting records](https://unixnu.com/porting/records)
- [UFS guide](https://unixnu.com/porting/ufs)
