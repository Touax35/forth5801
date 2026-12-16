#!/bin/sh
# runtests.sh SIM -- CamelForth/5801 regression on ucsim_lh5801.
#   smoke   threaded test image (no text interpreter), golden diff
#   sanity  interpreter transcript, golden diff
#   pc1500  PC-1500 keyboard/LCD layer on a fake ROM (tests/pcstub.asm)
#   autoload  camel58px: COLD interprets source text line by line
#   arith   seeded random arithmetic vs Python oracle  (skipped if QUICK=1)
#   core    Hayes core test suite, 0 errors expected    (skipped if QUICK=1)
# Run from the directory holding camel58.ihx / cameltst58.ihx.
SIM=$1
RUN=./tools/runforth.sh
OUT=tests/out
mkdir -p $OUT
fail=0
ok()  { echo "PASS  $1"; }
bad() { echo "FAIL  $1  ($2)"; fail=1; }

TIMEOUT=60 $RUN "$SIM" cameltst58.ihx /dev/null > $OUT/smoke.out
diff -u tests/smoke.expected $OUT/smoke.out > $OUT/smoke.diff && ok smoke || bad smoke "see $OUT/smoke.diff"

TIMEOUT=300 $RUN "$SIM" camel58.ihx tests/sanity.fth > $OUT/sanity.out
diff -u tests/sanity.expected $OUT/sanity.out > $OUT/sanity.diff && ok sanity || bad sanity "see $OUT/sanity.diff"

TIMEOUT=120 $RUN "$SIM" camel58pt.ihx tests/pc1500.fth > $OUT/pc1500.out
diff -u tests/pc1500.expected $OUT/pc1500.out > $OUT/pc1500.diff && ok "pc1500 (LCD/keyboard on fake ROM)" || bad pc1500 "see $OUT/pc1500.diff"

TIMEOUT=60 $RUN "$SIM" camel58pxt.ihx tests/autoload.fth > $OUT/autoload.out
diff -u tests/autoload.expected $OUT/autoload.out > $OUT/autoload.diff && ok "autoload (source text at COLD)" || bad autoload "see $OUT/autoload.diff"

if [ "${QUICK:-0}" != 1 ]; then
  cat tests/prelude.fth tests/arith.fth > $OUT/arith.fth
  TIMEOUT=900 $RUN "$SIM" camel58.ihx $OUT/arith.fth > $OUT/arith.out
  grep -q "ARITH DONE, FAILURES: 0 " $OUT/arith.out && ok arith || bad arith "see $OUT/arith.out"

  cat tests/prelude.fth tests/hayes/tester.fr tests/hayes/core.fr tests/core_end.fth > $OUT/core.fth
  TIMEOUT=900 $RUN "$SIM" camel58.ihx $OUT/core.fth > $OUT/core.out
  if grep -q "End of Core word set tests" $OUT/core.out && grep -q "#ERRORS: 0 " $OUT/core.out; then
    ok "core (Hayes)"
  else
    bad "core (Hayes)" "see $OUT/core.out"
  fi
fi
exit $fail
