; CAMEL58C.ASM: interactive console image.
; Same kernel as camel58.asm, but KEY waits for
; input instead of stopping at end of input.
INTERACTIVE = 1
	.include "camel58.asm"
