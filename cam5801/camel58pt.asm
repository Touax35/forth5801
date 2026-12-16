; CAMEL58PT.ASM: PC-1500 image + fake ROM (tests/pcstub.asm), runnable
; on ucsim: tests the PC-1500 I/O layer without a real PC-1500.
PCSTUB	=	1
	.include "camel58pc.asm"
