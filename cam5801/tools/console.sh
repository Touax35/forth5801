#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
# console.sh SIM IMAGE -- interactive CamelForth/5801 session on ucsim.
# Your terminal is the simif input file; Forth (ACCEPT) does the echo, so
# terminal echo is switched off while the simulator runs.  Leave with BYE.
set -eu
SIM=$1; IMG=$2
TTY=${CONSOLE_TTY:-/dev/tty}
TMP=$(mktemp -d)
cat > "$TMP/run.cmd" <<CMD
set hw simif rom 0x8000
set hw simif fin "$TTY"
reset
go
quit
CMD
saved=""
if [ -t 0 ]; then saved=$(stty -g); stty -echo; fi
restore() { [ -n "$saved" ] && stty "$saved"; rm -rf "$TMP"; }
trap restore EXIT
trap 'exit 130' INT TERM
"$SIM" -q -R 0 -e "exec \"$TMP/run.cmd\"" "$IMG" < /dev/null 2>&1 |
  awk '/^Simulation started/ {on=1; next}
       on && /^Stop at / {exit}
       on {print; fflush()}'
