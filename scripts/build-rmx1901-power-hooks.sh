#!/usr/bin/env bash
# Build kits/rmx1901/PowerHooks.c into the small archive the kernel link force-loads.
#
# Why a separate archive: the kernel's own storage shim (build/native-storage-base
# /StoragePlatformHooks.o) defines the same pointer *and* boot_progress_poll; linking it whole
# duplicates boot_progress_poll (libBootProgress.a already defines it) and omitting it leaves
# arm64_platform_sleep_hook undefined. See kits/rmx1901/PowerHooks.c for the full account.
#
#   bash scripts/build-rmx1901-power-hooks.sh
#
# Output: <tree>/build/rmx1901-hooks/libRmx1901PowerHooks.a
# The object is audited: exactly one global, defined, and arm64-macho.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
TREE=${TREE:-/home/user/UniXNU-src/out/rmx1901/ipados-17.7.11-21H461/rmx1901/tree}
TC=${UNIXNU_TOOLCHAIN:-/home/user/opt-toolchain}
CC=${CC_BIN:-$TC/llvm/bin/clang}
NM=${NM_BIN:-$TC/llvm/bin/llvm-nm}
AR=${AR_BIN:-$TC/llvm/bin/llvm-ar}
H="$TREE/build/xnu/ios-obj/EXPORT_HDRS"
OUT="$TREE/build/rmx1901-hooks"
SRC="$REPO/kits/rmx1901/PowerHooks.c"

[ -d "$H/osfmk" ] || { echo "no exported XNU headers under $H (build the kernel once)" >&2; exit 2; }
mkdir -p "$OUT"
"$CC" -c "$SRC" -o "$OUT/PowerHooks.o" \
  -target arm64-apple-ios17.0.0 -mkernel -O2 -fno-builtin -nostdlibinc \
  -D__ARM64__ -D__LP64__ -DKERNEL -DKERNEL_PRIVATE -DXNU_KERNEL_PRIVATE -DPRIVATE \
  -I "$H/osfmk" -I "$H/bsd" -I "$H/libkern" -I "$H/iokit" -I "$H/pexpert" -I "$H/security"
rm -f "$OUT/libRmx1901PowerHooks.a"
"$AR" rcs "$OUT/libRmx1901PowerHooks.a" "$OUT/PowerHooks.o"

syms=$("$NM" -g -U "$OUT/PowerHooks.o" | awk 'NF==3 {print $3}' | sort)
if [ "$syms" != "_arm64_platform_sleep_hook" ]; then
  echo "unexpected globals in PowerHooks.o:" >&2; echo "$syms" >&2; exit 3
fi
echo "built $OUT/libRmx1901PowerHooks.a ($(stat -c%s "$OUT/libRmx1901PowerHooks.a") B), globals: $syms"
