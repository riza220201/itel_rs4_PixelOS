#!/bin/bash
# pixelos-build.sh -- build PixelOS seventeen (Android 17) for the itel RS4 (a rented build server,
# or any host with ~50+ GiB of RAM + swap).
#
#   TOP=~/pixelos                         source tree
#   OUT_TARGET=$TOP/out                   a real out dir in the tree (default); a path elsewhere becomes
#                                         $TOP/out as a SYMLINK (an absolute OUT_DIR outside the tree
#                                         breaks soong's ci_test_package_zip.go, which assumes OUT_DIR=out)
#   PRODUCT=custom_S666LN RELEASE=cp2a VARIANT=userdebug GOAL=pixelos
#   DT_BRANCH=seventeen                   the branch the three RS4 repos must be on
#   DIRTY_OK=1                            build an uncommitted device tree (loud; never for a release)
#   KEEP_GOING=1                          m -k: report ALL walls of a first build in one run
#   JOBS=N                                m -jN. On a SHARED server set it: nproc counts every tenant's
#                                         cores, and the per-user cgroup memory cap is what a link storm hits
#   S666LN_IDENTITY=pixel10               opt-in device identity (device tree identity_pixel10.mk); unset =
#                                         the tree default (itel). The recipe decides, not the tree.
#
# Every preflight below has cost a real build on an earlier ROM of this device.
set -u
TOP="${TOP:-$HOME/pixelos}"
REC="$(cd "$(dirname "$0")" && pwd)"
OUT_TARGET="${OUT_TARGET:-$TOP/out}"
unset OUT_DIR OUT_DIR_COMMON_BASE
PRODUCT="${PRODUCT:-custom_S666LN}"
RELEASE="${RELEASE:-cp2a}"
VARIANT="${VARIANT:-userdebug}"
GOAL="${GOAL:-pixelos}"
DT_BRANCH="${DT_BRANCH:-seventeen}"
DT="$TOP/device/itel/S666LN"

die(){ echo "FATAL: $*"; exit 3; }
cd "$TOP" || exit 2

echo "== preflight"
# soong holds the whole module graph (~40-47 GB working set on A16); OOM-killed it reports
# "bootstrap failed". Usable = available RAM capped by any cgroup memory.max on the way up, plus swap.
MEM=$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)
cg=/sys/fs/cgroup$(awk -F: '$1=="0"{print $3}' /proc/self/cgroup)
while [ "${cg#/sys/fs/cgroup}" != "$cg" ] && [ "$cg" != /sys/fs/cgroup ]; do
  if [ -r "$cg/memory.max" ] && [ "$(cat "$cg/memory.max")" != max ]; then
    left=$(( ( $(cat "$cg/memory.max") - $(cat "$cg/memory.current") ) / 1073741824 ))
    [ "$left" -lt "$MEM" ] && MEM=$left
  fi
  cg=$(dirname "$cg")
done
SWAP=$(awk '/SwapFree/{print int($2/1048576)}' /proc/meminfo)
[ $(( ${MEM:-0} + ${SWAP:-0} )) -ge 50 ] || die "only ${MEM} GiB RAM + ${SWAP} GiB swap usable; soong's graph needs ~50+ GiB"

if [ "$OUT_TARGET" = "$TOP/out" ]; then
  [ -L "$TOP/out" ] && die "$TOP/out is a symlink, but OUT_TARGET=$TOP/out asks for a real directory"
  mkdir -p "$TOP/out" || die "cannot create $TOP/out"
elif ! mkdir -p "$OUT_TARGET"; then
  die "cannot create $OUT_TARGET"
elif [ -L "$TOP/out" ]; then
  [ "$(readlink -f "$TOP/out")" = "$(readlink -f "$OUT_TARGET")" ] || die "$TOP/out points at $(readlink -f "$TOP/out"), not $OUT_TARGET"
elif [ -e "$TOP/out" ]; then
  die "$TOP/out is a real directory; move it and make it a symlink to $OUT_TARGET"
else
  ln -s "$OUT_TARGET" "$TOP/out"
fi
FREE=$(df -BG --output=avail "$OUT_TARGET" | tail -1 | tr -dc 0-9)
if [ -d "$OUT_TARGET/soong" ]; then NEED=40; else NEED=250; fi
[ "${FREE:-0}" -ge "$NEED" ] || die "only ${FREE} GB free for the out dir $OUT_TARGET (need ${NEED})"

# boot animations are generated at parse time with ImageMagick on Lineage-based trees
command -v mogrify >/dev/null || die "ImageMagick (mogrify) is not installed"

# a sync and a build on one tree: the build reads a half-updated source
( exec 9>"$TOP/.sync.lock"; flock -n 9 ) || die "a repo sync holds $TOP/.sync.lock"

# chromium-webview synced as empty LFS pointers once (AICP 08-18). PixelOS seventeen's copy
# (AOSP 26Q2) carries no prebuilt APKs at all, only METADATA: check only what is there.
for a in arm arm64; do
  w=external/chromium-webview/prebuilt/$a/webview.apk
  [ -e "$w" ] || continue
  [ "$(stat -c %s "$w")" -gt 1000000 ] || die "$w is not a payload (git lfs pull there)"
done

# the local manifest the tree was synced with is the recipe's
cmp -s "$REC/local_manifests/S666LN.xml" .repo/local_manifests/S666LN.xml \
  || die ".repo/local_manifests/S666LN.xml differs from the recipe's local_manifests/S666LN.xml"

# the trees soong reads are the trees committed upstream (a build once carried reverted work)
for r in device/itel/S666LN device/itel/S666LN-kernel vendor/itel/S666LN; do
  [ -d "$r" ] || die "$r is missing"
  if [ -n "$(git -C "$r" status --porcelain 2>/dev/null)" ]; then
    [ "${DIRTY_OK:-0}" = 1 ] || die "$r has uncommitted changes (commit them, or DIRTY_OK=1 for a throwaway test)"
    echo "🔴 DIRTY_OK=1: $r is uncommitted; this build is not reproducible"
  fi
  echo "   $r $(git -C "$r" rev-parse --short HEAD) $(git -C "$r" log -1 --format=%s | cut -c1-60)"
done
# repo checks a revision out detached; the device tree's branch is what the manifest names
tr '\n' ' ' < .repo/local_manifests/S666LN.xml | grep -q "name=\"device_itel_S666LN\"[^>]*revision=\"$DT_BRANCH\"" \
  || die "the local manifest does not put device_itel_S666LN on $DT_BRANCH"

# the kernel import must be complete, or BoardConfig.mk stops after a long analysis
for f in Image.gz vmlinux.symvers IMPORTED; do
  [ -s "device/itel/S666LN-kernel/prebuilt/$f" ] || die "device/itel/S666LN-kernel/prebuilt/$f is missing"
done
echo "   kernel: $(sed -n 's/^kernel: *//p' device/itel/S666LN-kernel/prebuilt/IMPORTED | awk '{print $3}')"
echo "   RAM ${MEM} + swap ${SWAP} GiB usable, out -> $OUT_TARGET ${FREE} GB free"
echo "   identity: ${S666LN_IDENTITY:-itel (tree default)}"

# envsetup.sh and lunch read unset variables: no set -u past here.
set +u
[ -n "${S666LN_IDENTITY:-}" ] && export S666LN_IDENTITY
source build/envsetup.sh
lunch "${PRODUCT}-${RELEASE}-${VARIANT}" || { echo "LUNCH_FAILED"; exit 2; }
date "+BUILD_START %F %T"
J=${JOBS:+-j$JOBS}
if [ "${KEEP_GOING:-0}" = 1 ]; then echo "KEEP_GOING=1: m -k $J"; m $J -k "$GOAL"; else m $J "$GOAL"; fi
rc=$?
echo "BUILD_RC=$rc"
date "+BUILD_END %F %T"
[ "$rc" -eq 0 ] && ls -la "$TOP/out/target/product/S666LN/"*.zip 2>/dev/null
exit $rc
