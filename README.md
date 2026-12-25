# UniXNU-rmx1901

[UniXNU](https://unixnu.com/porting/) device repository for **realme X (RMX1901, Qualcomm SDM710)**, following the official format-2 device layout and [porting guide](https://unixnu.com/porting/device-repository).

Current OS profile: `ipados-17.7.11-21H461` (iPad7,1, arm64). Long-term target identity: iPhone X (iPhone10,3) / iOS 16.7.16.

## Status

| Stage | State |
| --- | --- |
| Format-2 configuration | Working: `defconfig`, `status --json`, `tree`, and the 13-area `porting-record.py check` pass |
| Clean-repo boot | In progress: v323 result not reproduced yet; v325 regressed to `disk0`; v326 built and flashed, awaiting result |
| Storage / root volume | v323 baseline reached `Early boot complete`, then `watchdogd` exited with `EXC_RESOURCE` and SpringBoard check-in timed out |
| Display / input | Not implemented |
| Full userland | Not working yet; launchd ran in the old v323 baseline |

Details and next actions: [`docs/BRINGUP-MATRIX.zh-CN.md`](docs/BRINGUP-MATRIX.zh-CN.md).

## Fixed issues

| Issue | Fix | Files |
| --- | --- | --- |
| No format-2 board definition | Added the complete device profile: OS/SoC selection, kernel config, DTS, boot arguments, source pins | `board.toml`, `porting.toml`, `feeds.toml`, `unixnu.lock`, `configs/`, `dts/`, `boot/` |
| ShengUfs lacks SDM710/SDM670 SoC constants | Enabled the SDM670 per-SoC constant block with `-DUFS_SOC_SDM670=1` | `configs/rmx1901_defconfig`, `scripts/apply-ufs-soc-constants.sh` |
| UFS root cannot proceed when firmware leaves SMMU bypass configured | Reuse the firmware-left TYPE=1 bypass stream group instead of taking over the SMMU | `patches/shengufs/0002-smmu-bypass-reuse.patch` |
| Early kernel output is not visible on device | Attach the framebuffer console early so boot progress and panics appear on screen | `patches/xnu/0001-arm-init-attach-framebuffer-console.patch` |
| Board lacks a platform sleep hook | Implemented `arm64_platform_sleep_hook` for rmx1901 | `kits/rmx1901/PowerHooks.c`, `scripts/build-rmx1901-power-hooks.sh` |
| Boot progress / watchdog policy missing | Carried the v323 baseline board package; kept the negative v324 `spawn-log` experiment out | `package/` |
| Baseline drift and misleading v203 status | Pinned `board.toml` to the v323 baseline and documented v203 as a binary snapshot only, not source | `board.toml`, `docs/evidence/v203-windows-snapshot.md` |

## Repository layout

| Path | Contents |
| --- | --- |
| `board.toml`, `porting.toml`, `feeds.toml`, `unixnu.lock` | Device description, porting record, source pins, lockfile |
| `configs/`, `dts/`, `boot/` | Kernel config, device tree, boot configuration |
| `package/` | Board-side boot progress and watchdog policy C sources |
| `patches/` | XNU, ShengUfs, UniXNU, and device patches |
| `kits/rmx1901/` | Board power hooks |
| `scripts/` | Patch application and local build helpers |
| `docs/` | Bring-up matrix, anchors, evidence, hardware notes |

## Build and check

With the UniXNU core source tree checked out as `$UNIXNU_SRC` and this repository as `$DEVICE`:

```sh
cd "$UNIXNU_SRC"
./unixnu defconfig rmx1901_defconfig -D "$DEVICE"
./unixnu fetch -D "$DEVICE"
./unixnu status --json -D "$DEVICE"
./unixnu tree -D "$DEVICE"
python3 scripts/porting-record.py check --device "$DEVICE"
```

Extracted firmware, seed images, trust-cache bundles, local toolchain paths, and built images are not committed. `.github/workflows/package.yml` is still the official template placeholder until a public UEFI firmware repository URL is available.

## Build notes

- Device-tree patches are applied after tree assembly by `scripts/apply-build-tree-patches.sh`; ShengUfs constants come from `scripts/apply-ufs-soc-constants.sh`.
- `BootWatchdogPolicy.c` recognizes the prefixless `disable-watchdogd` and `lite` flags, not the older `sheng-*` names.
- `aks=1` has no effect without `KeyStoreProbe` because the current `AppleKeyStoreState` fallback reports disabled.
- Do not pass `-v` when expecting backboardd to present; display bring-up requires the GOP/CPU-copy legacy display path.
- Do not write large `printf`/`copyin` work into interrupt-disabled or locked paths.

## Documentation

- [`docs/BRINGUP-MATRIX.zh-CN.md`](docs/BRINGUP-MATRIX.zh-CN.md) — official bring-up tables, per-stage status, and next actions
- [`docs/ANCHOR.md`](docs/ANCHOR.md) — source, submodule, and artifact anchors
- [`docs/evidence/`](docs/evidence/) — build and handset evidence
- [`docs/ufs-sdm710.md`](docs/ufs-sdm710.md) — SDM710 UFS notes
