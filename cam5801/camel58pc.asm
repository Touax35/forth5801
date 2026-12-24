; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; CAMEL58PC.ASM: PC-1500 image (keyboard + LCD through the ROM).
; Memory: CE-155 8 KB module, RAM 3800H-5FFFH (with the internal
; 4000H-47FFH).  Load the image at KORG and start it from BASIC
; with  CALL &3800 .  BYE returns to BASIC.
PC1500	=	1
	.ifndef	KORG
KORG	=	0x3800
	.endif
	.ifndef	EM
EM	=	0x6000
	.endif
	.include "camel58.asm"
