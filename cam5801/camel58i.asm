; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; ===============================================
; CAMEL58I.ASM: Terminal I/O for the ucsim
;   simulator interface (simif) at address SIF.
;   Protocol: write a command byte to SIF, then
;   write its argument / read its answer at SIF.
;     'p' c  print c            'f' -> 0|1 input?
;     'r'    -> c (0 at EOF)    's'  stop simulator
;   Run ucsim with:  set hw simif rom 0x8000
;                    set hw simif fin "file"
; Included from camel58.asm.
; ===============================================

;C EMIT     c --    output character to console
	HEAD	0
	.db	4
	.ascii	"EMIT"
EMIT:	INC	U
	LIN	U		; char, drop it
	PSH	A
	LDI	A,#'p
	STA	(SIF)
	POP	A
	STA	(SIF)
	NEXT

;X KEY?     -- f    return true if char waiting
	HEAD	0
	.db	4
	.ascii	"KEY?"
QUERYKEY:
	DEC	U
	DEC	U
	LDI	A,#'f
	STA	(SIF)
	LDA	(SIF)		; 0 or 1
	BZS	1$
	LDI	A,#0xFF
1$:	STA	(U)
	INC	U
	STA	(U)
	DEC	U
	NEXT

;C KEY      -- c    get character from keyboard
; LF is returned as CR, so that ACCEPT ends lines
; read from host text files.
; Batch build: at end of input, leave Forth (BYE).
; INTERACTIVE build: simif cannot tell "nothing
; typed yet" from end of file, so KEY waits for
; input forever; leave with BYE.
	HEAD	0
	.db	3
	.ascii	"KEY"
KEY:	LDI	A,#'f
	STA	(SIF)
	LDA	(SIF)
	.ifdef	INTERACTIVE
	BZS	KEY		; nothing yet: poll again
	.else
	BZS	BYE		; no more input: stop
	.endif
	LDI	A,#'r
	STA	(SIF)
	LDA	(SIF)
	CPI	A,#0x0A
	BZR	1$
	LDI	A,#0x0D
1$:	DEC	U
	SDE	U
	LDI	A,#0
	STA	(U)
	NEXT

;X BYE     i*x --    return to the simulator
	HEAD	0
	.db	3
	.ascii	"BYE"
BYE:	LDI	A,#'s
	STA	(SIF)
1$:	JMP	1$
