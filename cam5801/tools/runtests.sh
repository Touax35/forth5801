#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
# runtests.sh SIM -- CamelForth/5801 regression on ucsim_lh5801.
#   smoke   threaded test image (no text interpreter), golden diff
#   sanity  interpreter transcript, golden diff
#   pc1500  PC-1500 keyboard/LCD layer on a fake ROM (tests/pcstub.asm)
#   autoload  camel58px: COLD interprets source text line by line
#   cases   one test per tests/cases/NAME.fth, golden NAME.expected
#   sail    real PC-1500 ROM in the Sail emulator, tests/sail  (skipped if QUICK=1)
#   arith   seeded random arithmetic vs Python oracle  (skipped if QUICK=1)
#   core    Hayes core test suite, 0 errors expected    (skipped if QUICK=1)
# Every test appends one line to tests/history.csv (see tools/history.py).
# Run from the directory holding camel58.ihx / cameltst58.ihx.
set -eu
SIM=$1
RUN=./tools/runforth.sh
OUT=tests/out
mkdir -p $OUT
fail=0

# History: run id, build id (checksum of camel58.ihx), size, one row per test.
HIST=tests/history.csv
[ -f $HIST ] || echo "run,date,build,name,result,inst,clks,bytes" > $HIST
RUNID=$(date +%Y%m%d-%H%M%S)
BUILD=$(cksum < camel58.ihx | awk '{printf "%08x", $1}')
BYTES=$(python3 -c 'import sys; print(sum(int(l[1:3],16) for l in open(sys.argv[1]) if l.startswith(":")) - 2)' camel58.ihx)
export STATS=$OUT/stats
record() {  # record NAME RESULT
  set -- "$1" "$2" $(cat $STATS 2>/dev/null || echo "0 0")
  echo "$RUNID,$(date +%Y-%m-%d),$BUILD,$1,$2,$3,$4,$BYTES" >> $HIST
  rm -f $STATS
}
ok()  { echo "PASS  $1"; record "$2" PASS; }
bad() { echo "FAIL  $1  ($2)"; record "$3" FAIL; fail=1; }

TIMEOUT=60 $RUN "$SIM" cameltst58.ihx /dev/null > $OUT/smoke.out
diff -u tests/smoke.expected $OUT/smoke.out > $OUT/smoke.diff && ok smoke smoke || bad smoke "see $OUT/smoke.diff" smoke

TIMEOUT=300 $RUN "$SIM" camel58.ihx tests/sanity.fth > $OUT/sanity.out
diff -u tests/sanity.expected $OUT/sanity.out > $OUT/sanity.diff && ok sanity sanity || bad sanity "see $OUT/sanity.diff" sanity

TIMEOUT=120 $RUN "$SIM" camel58pt.ihx tests/pc1500.fth > $OUT/pc1500.out
diff -u tests/pc1500.expected $OUT/pc1500.out > $OUT/pc1500.diff && ok "pc1500 (LCD/keyboard on fake ROM)" pc1500 || bad pc1500 "see $OUT/pc1500.diff" pc1500

TIMEOUT=60 $RUN "$SIM" camel58pxt.ihx tests/autoload.fth > $OUT/autoload.out
diff -u tests/autoload.expected $OUT/autoload.out > $OUT/autoload.diff && ok "autoload (source text at COLD)" autoload || bad autoload "see $OUT/autoload.diff" autoload

# Cases: one file per test in tests/cases, run on the full interpreter image.
for f in tests/cases/*.fth; do
  [ -f "$f" ] || continue
  n=$(basename $f .fth)
  TIMEOUT=120 $RUN "$SIM" camel58.ihx $f > $OUT/case_$n.out
  diff -u tests/cases/$n.expected $OUT/case_$n.out > $OUT/case_$n.diff \
    && ok "case $n" case_$n || bad "case $n" "see $OUT/case_$n.diff" case_$n
done

if [ "${QUICK:-0}" != 1 ]; then
  if [ -x "${SAIL:-../../sail5801/build/strict/cpu_sail}" ] && [ -f camel58pc.bin ]; then
    ./tools/sailtest.py > $OUT/sail.out 2>&1 || true   # the lines below judge
    for n in $(sed -n 's/^PASS  sail //p' $OUT/sail.out); do ok "sail $n" sail_$n; done
    for n in $(sed -n 's/^FAIL  sail //p' $OUT/sail.out); do bad "sail $n" "see $OUT/sail.out" sail_$n; done
    grep -q "^PASS\|^FAIL" $OUT/sail.out || bad sail "see $OUT/sail.out" sail
  else
    bad sail "needs: make build in sail5801, and make pc1500" sail
  fi

  cat tests/prelude.fth tests/arith.fth > $OUT/arith.fth
  TIMEOUT=900 $RUN "$SIM" camel58.ihx $OUT/arith.fth > $OUT/arith.out
  grep -q "ARITH DONE, FAILURES: 0 " $OUT/arith.out && ok arith arith || bad arith "see $OUT/arith.out" arith

  cat tests/prelude.fth tests/hayes/tester.fr tests/hayes/core.fr tests/core_end.fth > $OUT/core.fth
  TIMEOUT=900 $RUN "$SIM" camel58.ihx $OUT/core.fth > $OUT/core.out
  if grep -q "End of Core word set tests" $OUT/core.out && grep -q "#ERRORS: 0 " $OUT/core.out; then
    ok "core (Hayes)" core
  else
    bad "core (Hayes)" "see $OUT/core.out" core
  fi
fi
exit $fail
