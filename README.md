# UniXNU-rmx1901

[UniXNU](https://unixnu.com/porting/) device repository for **realme X (RMX1901, Qualcomm SDM710)**, following the official format-2 device layout and [porting guide](https://unixnu.com/porting/device-repository).

Current OS profile: `ipados-17.7.11-21H461` (iPad7,1, arm64). Long-term target identity: iPhone X (iPhone10,3) / iOS 16.7.16.

## Status

- Format-2 configuration checks pass (`defconfig`, `status --json`, `tree`, and the 13-area `porting-record.py check`).
- Clean-repo boot has not yet reproduced the old v323 baseline result. v325 regressed to `disk0` only; v326 is built and flashed, waiting for result confirmation.
- The old v323 baseline reached `Early boot complete. Continuing system boot.`, then `watchdogd` exited with `EXC_RESOURCE` and SpringBoard check-in timed out.
- Display, input, and full userland are not yet functional. This repository tracks the bring-up matrix in [`docs/BRINGUP-MATRIX.zh-CN.md`](docs/BRINGUP-MATRIX.zh-CN.md).

## What this repository currently fixes

- **Format-2 device configuration**: `board.toml`, `porting.toml`, `feeds.toml`, `unixnu.lock`, `configs/rmx1901_defconfig`, `dts/rmx1901.dts`, and `boot/rmx1901.toml`.
- **ShengUfs SDM670 per-SoC constants**: enabled through `-DUFS_SOC_SDM670=1` and `scripts/apply-ufs-soc-constants.sh`.
- **UFS SMMU bypass reuse**: `patches/shengufs/0002-smmu-bypass-reuse.patch` reuses a TYPE=1 bypass stream group left by firmware.
- **Early framebuffer console**: `patches/xnu/0001-arm-init-attach-framebuffer-console.patch` keeps early kernel logs visible on screen.
- **Board power hook**: `kits/rmx1901/PowerHooks.c` provides `arm64_platform_sleep_hook` and is built by `scripts/build-rmx1901-power-hooks.sh`.
- **Board package**: `package/` keeps the v323 baseline files (`BootProgress`, `BootWatchdogPolicy`, `BootDiagExport`, etc.); v324's `rmx1901-spawn-log` experiment is intentionally excluded.
- **Baseline boundary**: `board.toml` matches the v323 baseline configuration. Old v203 exists only as a binary/AVB snapshot, not as source; see [`docs/evidence/v203-windows-snapshot.md`](docs/evidence/v203-windows-snapshot.md).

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

With [`UniXNU-src`](https://github.com/UniXNU/UniXNU-src) checked out as `$UNIXNU_SRC` and this repository as `$DEVICE`:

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
+ Do not write large `printf`/`copyin` work into interrupt-disabled or locked paths.

## Documentation

- [`docs/BRINGUP-MATRIX.zh-CN.md`](docs/BRINGUP-MATRIX.zh-CN.md) — official bring-up tables, per-stage status, and next actions
- [`docs/ANCHOR.md`](docs/ANCHOR.md) — source, submodule, and artifact anchors
- [`docs/evidence/`](docs/evidence/) — build and handset evidence
- [`docs/ufs-sdm710.md`](docs/ufs-sdm710.md) — SDM710 UFS notes
