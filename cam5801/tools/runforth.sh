#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
# runforth.sh SIM IMAGE INPUT -- run CamelForth/5801 on ucsim with INPUT fed
# through simif; prints only what Forth printed.  TIMEOUT (seconds, default 60)
# stops a hung run; the partial output is still printed, followed by a
# "*** TIMEOUT" line.  If STATS names a file, "inst clks" of the run go there.
set -eu
SIM=$1; IMG=$2; IN=$3
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cp "$IN" "$TMP/in.fth" 2>/dev/null || : > "$TMP/in.fth"
cat > "$TMP/run.cmd" <<CMD
set hw simif rom 0x8000
set hw simif fin "$TMP/in.fth"
reset
go
state
quit
CMD
rc=0
timeout "${TIMEOUT:-60}" "$SIM" -q -R 0 -e "exec \"$TMP/run.cmd\"" "$IMG" \
  < /dev/null > "$TMP/out" 2>&1 || rc=$?
# STATS=file: write "inst clks" of the run (from the ucsim "state" command)
[ -n "${STATS:-}" ] && awk '/^Inst=/ {i=$2}
    /^Total time since last reset/ {c=$(NF-1); sub(/\(/,"",c)}
    END {print (i==""?0:i), (c==""?0:c)}' "$TMP/out" > "$STATS"
awk '/^Simulation started/ {on=1; next}
     on && /^Stop at / {exit}
     on && /^$/ {blank++; next}
     on {while (blank > 0) {print ""; blank--}; print}' "$TMP/out" |
  sed -e 's/\r$//'
[ $rc -eq 124 ] && echo "*** TIMEOUT"
exit 0
