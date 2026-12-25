#!/usr/bin/env bash
# Put the device repo's driver-level patches into the actual build inputs, then verify. The build
# driver only applies [kernel].patch_series (patches/xnu/series), so anything under patches/unixnu
# or patches/shengufs would otherwise be recorded-but-inactive.
#
#   1. patches/shengufs/0001-per-soc-constants.patch -> the ShengUfs feed the tree links
#      (delegated to scripts/apply-ufs-soc-constants.sh, which also checks both constant blocks)
#   2. patches/unixnu/0003-driver-warning-parity.patch -> tree/scripts/build-arm-driver.py
#      (the tree keeps a copy of the scripts, so editing the core checkout alone changes nothing)
#   3. reports whether patches/unixnu/0001 (the XNU_UFS_SOC -> -DUFS_SOC_<soc> hook) is present
#      in that same copy
#
#   bash scripts/apply-build-tree-patches.sh           # apply + verify
#   bash scripts/apply-build-tree-patches.sh --check    # verify only
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
TREE=${TREE:-/home/user/UniXNU-src/out/rmx1901/ipados-17.7.11-21H461/rmx1901/tree}
CHECK=
[ "${1:-}" = "--check" ] && CHECK=1
rc=0

echo "== ShengUfs constants (feed)"
if [ -n "$CHECK" ]; then
  bash "$REPO/scripts/apply-ufs-soc-constants.sh" --check || rc=3
else
  bash "$REPO/scripts/apply-ufs-soc-constants.sh" || rc=3
fi

echo "== build-arm-driver.py: warning parity (tree copy)"
DRIVER="$TREE/scripts/build-arm-driver.py"
[ -f "$DRIVER" ] || { echo "missing $DRIVER" >&2; exit 2; }
if grep -q 'Wno-missing-designated-field-initializers' "$DRIVER"; then
  echo "   present"
elif [ -n "$CHECK" ]; then
  echo "   MISSING: drivers compile with -Werror against XNU's own kalloc_type_view and fail" >&2
  rc=3
else
  ( cd "$TREE" && git apply --check "$REPO/patches/unixnu/0003-driver-warning-parity.patch" 2>/dev/null ) \
    || patch -p1 --dry-run -d "$TREE" < "$REPO/patches/unixnu/0003-driver-warning-parity.patch" >/dev/null
  patch -p1 -d "$TREE" < "$REPO/patches/unixnu/0003-driver-warning-parity.patch"
  echo "   applied"
fi

echo "== build-arm-driver.py: XNU_UFS_SOC hook"
if grep -q "XNU_UFS_SOC" "$DRIVER"; then
  echo "   present"
else
  echo "   MISSING: apply patches/unixnu/0001-driver-soc-define.patch to the tree copy" >&2
  rc=3
fi

[ $rc -eq 0 ] && echo "build inputs: ok"
exit $rc
