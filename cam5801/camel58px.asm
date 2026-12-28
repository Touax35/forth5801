; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; CAMEL58PX.ASM: PC-1500 image for a large RAM (the Sail emulator's
; extended RAM, --xram: ME0 0000H-3FFFH, 4800H-6FFFH, 8000H-BFFFH, with
; the internal 4000H-47FFH).  Kernel and dictionary in 0000H-6FFFH;
; COLD interprets the source text at AUTOLOAD (8000H: a length cell,
; then lines ending with LF) when its length is not 0.  Load the image
; at 0000H and start it from BASIC with  CALL &0 .  BYE returns to BASIC.
	.ifndef	KORG
KORG	=	0x0000
	.endif
	.ifndef	EM
EM	=	0x7000
	.endif
	.ifndef	AUTOLOAD
AUTOLOAD =	0x8000
	.endif
; BYE gives BASIC an empty program when its program pointer is in the RAM
; of Forth (below 4000H): at BASPROG, or above the dictionary when that is
; longer.
BASPROG	=	0x40C5
	.include "camel58pc.asm"
