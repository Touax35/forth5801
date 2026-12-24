; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; CAMELTST58.ASM: threaded smoke-test image.
; Same kernel as camel58.asm, but RESET enters
; TSTMAIN (in cameltsw.asm) instead of COLD.
TESTMAIN = TSTMAIN
	.include "camel58.asm"
