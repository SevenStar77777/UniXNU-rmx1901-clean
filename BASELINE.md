# rmx1901 UniXNU baseline (pre-v319 cleanup)

Snapshot date: 2026-12-25. This tag records the working tree that produced the last
known bootable image, v317, before any v319 cleanup or payload regeneration.

## v317 artifacts

- Image: `/home/user/mk271/317-avb.img`
  - SHA-256: `51fb624e9ea1fff0da020941f1bef23db53e58870667cb27c7653bb1426fc0f5`
- Payload files (from `/home/user/mk271/317/f5.img` / `317-raw.img` was not yet
  re-extracted in this commit):
  - kernel: `f395c89ce4d0efef4efe34d3458f96f72c163e119aaa458a02216c0c93335242`
  - trust bundle: `7416ca4f8377146626bb284e2133c76bee6cb4e3ee0af5d648b186235a7323a7`
  - ADT (`316/adt-nobm.bin`): `1f74e6af106e01de913e68bf9fe0104ae3cd03720e0c63975a3a98df1bff9278`
  - seed (`mk271/data-seed.dbr`): `35605b9567864173f6f521a8d9e75a320efee118f1a39eefff6e1cc8bca49a69`
- OS profile: `ipados-17.7.11-21H461` (iPad7,1, 21H461)
- Board kernel args at v317 include `panic_on_crash_disabled=1`, `sheng-disable-watchdogd=1`,
  `sheng-lite=1`; none of these are changed in this baseline commit.

## Provenance note

Everything in this repository is committed as a reproducible snapshot of the local
working tree. Some files are copied from or adapted from reference ports (alioth,
rmx1971, sirius, dizi/ruan); individual provenance and removal decisions are tracked
in the follow-up v319 cleanup commits and `docs/` notes, not inferred here.