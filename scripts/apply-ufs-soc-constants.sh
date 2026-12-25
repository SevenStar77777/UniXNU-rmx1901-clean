#!/usr/bin/env bash
# Apply patches/shengufs/0001-per-soc-constants.patch to the ShengUfs feed that the build tree
# links (tree/drivers/ShengUfs -> out/feeds/ShengUfs-<hash>), then verify the constant table in
# both directions with the preprocessor. Idempotent: if UfsSocConstants.h is already there it only
# verifies.
#
# Why this exists: board.toml patch_series only carries the XNU series (patches/xnu/series). The
# device-level driver patches are recorded in patches/ but the build driver never applies them, so
# a build after `unixnu tree` silently compiles ShengUfs with the SM8550 block (stream 0x60, SMMU
# window 0xd0000) even though the defconfig says CONFIG_XNU_UFS_SOC="SDM670". See docs/ufs-sdm710.md
# section 3-2.
#
#   bash scripts/apply-ufs-soc-constants.sh            # apply if needed, then verify
#   bash scripts/apply-ufs-soc-constants.sh --check    # verify only, never write
#
# Exit codes: 0 ok; 2 missing feed/patch; 3 table mismatch.
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
TREE=${TREE:-/home/user/UniXNU-src/out/rmx1901/ipados-17.7.11-21H461/rmx1901/tree}
PATCH="$REPO/patches/shengufs/0001-per-soc-constants.patch"
CHECK_ONLY=
case ${1:-} in
  --check) CHECK_ONLY=1 ;;
  "") ;;
  *) echo "unknown argument: $1" >&2; exit 2 ;;
esac

[ -d "$TREE/drivers/ShengUfs" ] || { echo "no ShengUfs in tree: $TREE" >&2; exit 2; }
FEED=$(readlink -f "$TREE/drivers/ShengUfs")
[ -f "$PATCH" ] || { echo "no patch: $PATCH" >&2; exit 2; }
echo "feed: $FEED"
echo "revision: $(git -C "$FEED" log -1 --format='%h %s' 2>/dev/null || echo 'not a git checkout')"

if [ -f "$FEED/UfsSocConstants.h" ]; then
  echo "constants header: present (patch already applied)"
else
  if [ -n "$CHECK_ONLY" ]; then
    echo "constants header: MISSING (build would use the SM8550 block)" >&2
    exit 3
  fi
  git -C "$FEED" apply --check "$PATCH" || { echo "patch does not apply cleanly" >&2; exit 3; }
  git -C "$FEED" apply "$PATCH"
  echo "constants header: applied"
fi

# patches/shengufs/0002: the ABL on SDM670/SDM710 leaves the storage stream bypassed in a
# masked 32-stream group (SMR 0x001f0100, S2CR.TYPE=1, i.e. <&apps_smmu 0x100 0xf> rounded up).
# Upstream's planner refuses any matched group with a non-zero mask ("conflicting UFS stream
# mapping"), so bring-up ends before the first read. The device repository's own driver
# (devpkg3/drivers/ShengUfs@2026-12-17) fixed exactly this by accepting a group that is already
# TYPE=1 untouched: no register written, nothing to collide with.
SMMU_PATCH="$REPO/patches/shengufs/0002-smmu-bypass-reuse.patch"
[ -f "$SMMU_PATCH" ] || { echo "no patch: $SMMU_PATCH" >&2; exit 2; }
if grep -q "bypassed" "$FEED/SmmuTakeover.h"; then
  echo "smmu bypass-reuse: present (patch already applied)"
else
  if [ -n "$CHECK_ONLY" ]; then
    echo "smmu bypass-reuse: MISSING (upstream refuses the masked bypass group)" >&2
    exit 3
  fi
  git -C "$FEED" apply --check "$SMMU_PATCH" || { echo "smmu patch does not apply cleanly" >&2; exit 3; }
  git -C "$FEED" apply "$SMMU_PATCH"
  echo "smmu bypass-reuse: applied"
fi
[ "$(grep -c "bypassed" "$FEED/SmmuTakeover.h")" -ge 3 ] || {
  echo "smmu bypass-reuse: incomplete ($(grep -c bypassed "$FEED/SmmuTakeover.h") sites)" >&2; exit 3; }

# The table, both ways. Values are the ones docs/ufs-sdm710.md section 2 transcribes from
# gcc-sdm845.c and the phone's own builtin.dtb; SM8550 is what upstream ships today.
probe=$(mktemp)
trap 'rm -f "$probe"' EXIT
cat > "$probe" <<'EOF'
#include "UfsSocConstants.h"
GDSCR GCC_UFS_PHY_GDSCR
AXI GCC_UFS_PHY_AXI_ENABLE
AHB GCC_UFS_PHY_AHB_ENABLE
TX0 GCC_UFS_PHY_TX_SYMBOL0_ENABLE
RX0 GCC_UFS_PHY_RX_SYMBOL0_ENABLE
UNIPRO GCC_UFS_PHY_UNIPRO_CORE_ENABLE
ICE GCC_UFS_PHY_ICE_CORE_ENABLE
AUX GCC_UFS_PHY_PHY_AUX_ENABLE
RX1 GCC_UFS_PHY_RX_SYMBOL1_ENABLE
AGGRE GCC_AGGRE_UFS_PHY_AXI_ENABLE
MEMPHY GCC_UFS_MEM_PHY_PAGE
SMMUWIN UFS_SMMU_WINDOW
STREAM UFS_STREAM_ID
EOF
CC_BIN=${CC_BIN:-/home/user/opt-toolchain/llvm/bin/clang}
[ -x "$CC_BIN" ] || CC_BIN=$(command -v clang || command -v gcc)
# The Apple clang in the toolchain has no default triple; the values do not depend on it.
run_table () {  # $1 = define or empty
  if [ -n "${1:-}" ]; then
    "$CC_BIN" -E -P -x c++ -target arm64-apple-ios16.0 "-D$1" -I "$FEED" "$probe"
  else
    "$CC_BIN" -E -P -x c++ -target arm64-apple-ios16.0 -I "$FEED" "$probe"
  fi | tr -s ' \n' ' \n' | sed 's/[UuLl]\+$//' | grep -v '^$'
}

expect () {  # $1 = label, $2 = got table, $3.. = "key=value" pairs
  local label=$1 got=$2; shift 2
  local bad=0
  echo "-- $label"
  for pair in "$@"; do
    local k=${pair%%=*} v=${pair#*=}
    local have
    have=$(printf '%s\n' "$got" | awk -v k="$k" '$1==k{print $2}')
    if [ "$have" = "$v" ]; then
      printf '   %-8s %s\n' "$k" "$have"
    else
      printf '   %-8s %s (expected %s)\n' "$k" "$have" "$v"; bad=1
    fi
  done
  return $bad
}

sdm670=$(run_table UFS_SOC_SDM670)
sheng=$(run_table "")
rc=0
expect "SDM670 (CONFIG_XNU_UFS_SOC=SDM670)" "$sdm670" \
  GDSCR=0x77004 AXI=0x7700c AHB=0x77010 TX0=0x77014 RX0=0x77018 UNIPRO=0x77054 \
  ICE=0x77058 AUX=0x7708c RX1=0x770a8 AGGRE=0x82024 MEMPHY=0x8c000 \
  SMMUWIN=0x80000 STREAM=0x100 || rc=3
expect "SM8550 (no selector, upstream behaviour)" "$sheng" \
  GDSCR=0x77004 AXI=0x77018 AHB=0x77024 TX0=0x77028 RX0=0x7702c UNIPRO=0x77068 \
  ICE=0x77074 AUX=0x770b0 RX1=0x770cc AGGRE=0x770e4 MEMPHY=0x9e000 \
  SMMUWIN=0xd0000 STREAM=0x60 || rc=3

if [ $rc -eq 0 ]; then echo "table: ok (both blocks match the documented values)"; fi
exit $rc
