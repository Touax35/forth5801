; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; AUTOLOAD.ASM: source text for camel58pxt (see camel58px.asm):
; a length cell, then lines that end with LF.  The \ comment must
; end at its line, or SQ would not be defined.  D0 is the stack depth
; seen by a line of the text: 0, as before EVAL-LINES.
	.area	AUTOTEXT (ABS)
	.org	AUTOLOAD
	.dw	ATEXTE-ATEXT
ATEXT:	.ascii	": \ SOURCE NIP >IN ! ; IMMEDIATE"
	.db	0x0A
	.ascii	"\ a comment line"
	.db	0x0A
	.ascii	": SQ DUP * ; \ square"
	.db	0x0A
	.ascii	"7 SQ ."
	.db	0x0A
	.ascii	"DEPTH CONSTANT D0"
	.db	0x0A
ATEXTE:
