# Evidence index

This directory holds the command output and versioned build records for the clean rmx1901 device repository.

- `cb0-status.json`, `cb0-tree.log`, `cb0-core-submodules.txt` — CB0 configuration checks against UniXNU-src `78ad63bb09ac0aed020d8d6549315c8a68828754` (13 structured areas checked).
- `v203-windows-snapshot.md` — verified Windows `E:\v203` binary/AVB snapshot: hashes, TOML args, build provenance, and why it is not a source baseline.
- `v325-ufs-soc-constants.md` — v325 build: ShengUfs SDM670 constants enabled (`-DUFS_SOC_SDM670=1`).
- `v326-smmu-bypass-reuse.md` — v326 build: reuse a firmware-left SMMU bypass stream group without register writes.
- `v324-boot-args-spawn-log.md` — inherited v324 record, kept for provenance only.

Boundary: the clean repository has not yet reproduced the old v323/v324 handset boot. v325/v326 are built candidates and `hardware_tested` remains false until a clean handset run is recorded here. The v203 snapshot exists, but only as binary artifacts on the Windows host; no source snapshot for v203 is available.
