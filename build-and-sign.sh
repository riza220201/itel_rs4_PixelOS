#!/bin/bash
# build-and-sign.sh -- PixelOS seventeen for the itel RS4: build, then release-sign, detached, with a VERDICT.
#
#   setsid nohup bash ~/itel_rs4_PixelOS/build-and-sign.sh > /dev/null 2>&1 < /dev/null &
#   (it prints its run dir first; poll <run>/VERDICT, never the PID: setsid forks)
#
#   SIGN=1 (default)  user build + sign-release.sh (sign_target_files_apks -d $KEYS, default
#                     ~/rs4-release-keys, then ota_from_target_files -k); GOAL defaults to
#                     "pixelos target-files-package" (PixelOS keeps only a target-files DIRECTORY).
#                     The verdict's artifact is then the SIGNED zip.
#   SIGN=0            the build alone (test keys; never released).
#   Every pixelos-build.sh variable (TOP, OUT_TARGET, PRODUCT, RELEASE, VARIANT, GOAL, JOBS,
#   KEEP_GOING, DIRTY_OK, S666LN_IDENTITY) passes through.
#
# Ported from the AICP recipe: verification first, and any exit leaves a verdict -- silence must
# never read as success.
set -u
TOP="${TOP:-$HOME/pixelos}"
REC="${REC:-$(cd "$(dirname "$0")" && pwd)}"
SIGN="${SIGN:-1}"
VARIANT="${VARIANT:-user}"
export TOP SIGN VARIANT
[ "$SIGN" = 1 ] && export GOAL="${GOAL:-pixelos target-files-package}"
KEYS="${KEYS:-$HOME/rs4-release-keys}"

RUN="$TOP/tmp-release/run-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$RUN" || exit 2
D="$RUN/driver.log"; V="$RUN/VERDICT"; B="$RUN/build.log"
say(){ echo ">>> $*" | tee -a "$D"; }
die(){ echo "FAIL $1" > "$V"; say "VERDICT FAIL $1"; exit 1; }
trap '[ -s "$V" ] || { echo "FAIL unexpected-exit" > "$V"; say "VERDICT FAIL unexpected-exit"; }' EXIT

echo "$RUN"
say "RUN $RUN"
say "START $(date -u +%FT%TZ) VARIANT=$VARIANT SIGN=$SIGN GOAL=${GOAL:-pixelos} identity=${S666LN_IDENTITY:-itel}"
if [ "$SIGN" = 1 ]; then
  [ "$VARIANT" = user ] || die "SIGN=1 needs VARIANT=user (got $VARIANT)"
  [ -d "$KEYS" ] || die "SIGN=1 but no key directory $KEYS"
fi

# Trust BOTH the exit status and the printed BUILD_RC.
say "STAGE build"
bash "$REC/pixelos-build.sh" > "$B" 2>&1
BRC=$?
IRC=$(grep -oE '^BUILD_RC=[0-9]+' "$B" | tail -1 | cut -d= -f2)
say "BUILD_RC=$BRC inner=${IRC:-none}"
if [ "$BRC" -ne 0 ] || [ "${IRC:-1}" != "0" ]; then
  say "TAIL: $(grep -E 'FATAL|FAILED:|ninja: error|error:|LUNCH_FAILED' "$B" | tail -3 | tr '\n' '|')"
  die "build rc=$BRC inner=${IRC:-none}"
fi

OUTP="$TOP/out/target/product/S666LN"
Z=$(ls -t "$OUTP"/PixelOS_S666LN*.zip 2>/dev/null | grep -v -- '-signed\.zip$' | head -1)
[ -n "$Z" ] || die "artifact-not-found in $OUTP"
[ "$Z" -nt "$RUN" ] || die "newest artifact $Z predates this run (the build made none)"

# The image mode, from the built props (load order system -> system_ext -> vendor -> product; the
# last value is the one init keeps).
getp(){ cat "$OUTP/system/build.prop" "$OUTP/system_ext/etc/build.prop" "$OUTP/vendor/build.prop" \
  "$OUTP/product/etc/build.prop" 2>/dev/null | grep "^$1=" | tail -1 | cut -d= -f2-; }
ADBSEC=$(getp ro.adb.secure); DBG=$(getp ro.debuggable); BT=$(getp ro.build.type)
say "PROPS ro.build.type=$BT ro.debuggable=$DBG ro.adb.secure=$ADBSEC"
[ "$ADBSEC" = 1 ] || die "ro.adb.secure=$ADBSEC (adb without authorisation is never released)"

if [ "$SIGN" = 1 ]; then
  [ "$BT" = user ] && [ "$DBG" = 0 ] || die "SIGN=1 but the image is not user + ro.debuggable=0"
  SNAME="$(basename "${Z%.zip}")-signed"
  say "STAGE sign (unsigned test-keys artifact kept: $Z)"
  TOP="$TOP" KEYS="$KEYS" bash "$REC/sign-release.sh" "$SNAME" > "$RUN/sign.log" 2>&1 \
    || { say "TAIL: $(tail -4 "$RUN/sign.log" | tr '\n' '|')"; die "sign"; }
  Z="$OUTP/$SNAME.zip"
  [ -f "$Z" ] || die "signed artifact missing: $Z"
  say "SIGNED: $(grep -E 'signer DN|ota signer|OK: signed' "$RUN/sign.log" | tr -s ' ' | tr '\n' '|')"
fi
say "ARTIFACT $Z  $(stat -c %s "$Z") B"
say "SHA256 $(sha256sum "$Z" | cut -d' ' -f1)"
echo "OK artifact=$Z" > "$V"
say "VERDICT OK $(date -u +%FT%TZ)"
