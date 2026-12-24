; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; CAMEL58C.ASM: interactive console image.
; Same kernel as camel58.asm, but KEY waits for
; input instead of stopping at end of input.
INTERACTIVE = 1
	.include "camel58.asm"
