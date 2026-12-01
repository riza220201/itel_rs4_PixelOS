#!/bin/bash
# tools/discover-clashes.sh -- run on the BUILD HOST inside the synced tree ($TOP, default ~/pixelos).
# Analysis only (m nothing). It EDITS vendor/itel/S666LN/Android.bp as a scratch copy to reveal every
# "partition is different" clash in one sitting; restore it with `git -C vendor/itel/S666LN checkout -- .`
# before any sync or real build. Fix the clashes in the device tree (extract-files.py), never here.
# Discovery only: repeatedly run soong analysis, collect "partition is different" modules, drop them from a
# SCRATCH copy of vendor/itel/S666LN/Android.bp, until analysis passes or another error class appears.
cd "${TOP:-$HOME/pixelos}" || exit 1
set +u
source build/envsetup.sh >/dev/null 2>&1
lunch custom_S666LN-cp2a-userdebug >/dev/null 2>&1 || { echo LUNCH_FAILED; exit 2; }
BP=vendor/itel/S666LN/Android.bp
: > ~/discover-clashes.txt
for i in $(seq 1 40); do
  m nothing > ~/discover-run.log 2>&1; rc=$?
  errs=$(grep -o 'module "[^"]*" variant "[^"]*"[^:]*: partition is different' ~/discover-run.log | sed 's/module "\([^"]*\)".*/\1/' | sort -u)
  if [ -z "$errs" ]; then echo "round $i rc=$rc: no partition errors"; grep -m5 '^error:\|FAILED' ~/discover-run.log; break; fi
  echo "round $i: $(echo $errs | tr '\n' ' ')"
  for e in $errs; do
    echo "$e" >> ~/discover-clashes.txt
    python3 - "$BP" "$e" <<'PY'
import re,sys
bp,name=sys.argv[1:3]; s=open(bp).read()
pat=re.compile(r'\n\w+ \{\n    name: "'+re.escape(name)+r'",.*?\n\}\n', re.S)
n=len(pat.findall(s)); s=pat.sub('\n',s); open(bp,'w').write(s); print('   dropped',name,n)
PY
  done
done
