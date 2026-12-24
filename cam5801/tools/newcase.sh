#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
# newcase.sh SIM NAME -- record tests/cases/NAME.expected from the current
# camel58.ihx.  Read the file before you commit it: it becomes the oracle.
set -eu
SIM=$1; N=$2
[ -f tests/cases/$N.fth ] || { echo "no tests/cases/$N.fth"; exit 1; }
TIMEOUT=${TIMEOUT:-120} ./tools/runforth.sh "$SIM" camel58.ihx tests/cases/$N.fth > tests/cases/$N.expected
cat tests/cases/$N.expected
! grep -q '^\*\*\* TIMEOUT' tests/cases/$N.expected
