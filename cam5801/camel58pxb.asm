; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; CAMEL58PXB.ASM: camel58px + fake ROM (tests/pcstub.asm), with the simif
; port at A000H instead of 8000H, runnable on ucsim
; (set hw simif rom 0xA000).  Its kernel (KORG..ENDDICT) is byte for byte
; the one of camel58px, and 8000H (AUTOLOAD) holds nothing: a program
; compiled on it with ucsim runs on camel58px.  forth5801/forthsh builds its
; PC-1500 image this way (tools/pc1500img.py).
PCSTUB	=	1
SIF	=	0xA000
	.include "camel58px.asm"
