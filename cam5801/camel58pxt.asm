; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; CAMEL58PXT.ASM: camel58px + fake ROM (tests/pcstub.asm) + a short
; source text at AUTOLOAD (tests/autoload.asm), runnable on ucsim:
; tests that COLD interprets the text line by line.
; The text is at 9000H: 8000H is the simif port on ucsim.
PCSTUB	=	1
AUTOLOAD =	0x9000
	.include "camel58px.asm"
	.include "tests/autoload.asm"
