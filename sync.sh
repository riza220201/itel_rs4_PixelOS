#!/bin/bash
# sync.sh [repo sync args...] -- PixelOS seventeen (Android 17) + the itel RS4 local manifest.
#
#   TOP=~/pixelos (default)
#
# First time (once per checkout):
#   repo init -u https://github.com/PixelOS-AOSP/android_manifest.git -b seventeen-qpr2 --git-lfs --depth=1 --no-clone-bundle
#   mkdir -p .repo/local_manifests && cp <recipe>/local_manifests/S666LN.xml .repo/local_manifests/
#
# - single instance (flock): two repo syncs on one .repo is a known trap
# - shallow: depth comes from `repo init --depth=1`; a retry into a half-fetched project goes FULL
#   depth -> delete its .repo/projects AND .repo/project-objects entries before re-syncing it
# - stall timeout via env, per run (a global http.lowspeedlimit 0 never times out)
# - rc 0 is not verification: pixelos-build.sh checks the local manifest and the trees again
set -u
TOP="${TOP:-$HOME/pixelos}"
exec 9>"$TOP/.sync.lock"
flock -n 9 || { echo "another sync holds $TOP/.sync.lock"; exit 1; }
export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60
cd "$TOP" || exit 1
echo "$(date '+%F %T') start"
repo sync -c -j8 --no-tags --no-clone-bundle --optimized-fetch --retry-fetches=5 "$@"
rc=$?
echo "$(date '+%F %T') end rc=$rc"
echo "$rc" > "$TOP/.sync-rc"
exit $rc
