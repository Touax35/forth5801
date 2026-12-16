; ===============================================
; PCSTUB.ASM: fake PC-1500 ROM routines for ucsim
;   Lets the PC-1500 I/O layer (camel58p.asm) run
;   on ucsim.  Each routine follows the contract in
;   the PC-1500 Technical Reference Manual (5-4):
;     E243H  key scan II   -> A = key code (waits)
;     E42CH  key scan I    -> A = key held or 0
;     ED57H  one char      A at cursor (7875H)/6
;     ED3BH  n chars       XL chars at (U), from left
;     ED00H  n chars       A chars at (U), at cursor/6
;     EDEFH  graphic col   prints {gfx dot,pat}
;     E33FH  power off     prints {power off}
;     D300H  (test only)   A+1 X+1 Y+1 U+1, C=1
;   The "LCD" is a 26-byte buffer.  Each time Forth
;   waits for a key after ENTER (or at start), the
;   stub prints the LCD line as  [....]  through
;   simif, so a transcript shows what the PC-1500
;   would display.  Keys come from the simif input
;   file (LF -> ENTER); at end of input the
;   simulator stops.  The routines deliberately
;   destroy X, Y and U, as ROM routines may.
; Included from camel58.asm when PCSTUB is defined.
; ===============================================

STUBLCD	=	0x7600		; 26-byte line buffer
STUBLAST =	0x7620		; last key returned

	.area	PCSTUB (ABS)

	.org	0xD000
; fake BASIC "CALL &KORG": start Forth like BASIC
; would, and report when BYE returns.
STUBBOOT:
	LDI	S,#0x7BFF
	SJP	RESET
	LDI	XH,#>SBYEMSG
	LDI	XL,#<SBYEMSG
	LDI	UL,#15		; 16 chars
1$:	LDI	A,#'p
	STA	(SIF)
	LIN	X
	STA	(SIF)
	LOP	.+2-1$
	LDI	A,#'s
	STA	(SIF)
	JMP	.
SBYEMSG: .ascii	"[back in BASIC]"
	.db	0x0A
; key scan II
SKEYW:	LDA	(STUBLAST)
	CPI	A,#0x0D
	BZR	2$
	LDI	A,#'p		; show the LCD line
	STA	(SIF)
	LDI	A,#'[
	STA	(SIF)
	LDI	XH,#>STUBLCD
	LDI	XL,#<STUBLCD
	LDI	UL,#25
1$:	LDI	A,#'p
	STA	(SIF)
	LIN	X
	STA	(SIF)
	LOP	.+2-1$
	LDI	A,#'p
	STA	(SIF)
	LDI	A,#']
	STA	(SIF)
	LDI	A,#'p
	STA	(SIF)
	LDI	A,#0x0A
	STA	(SIF)
2$:	LDI	A,#'f		; input left?
	STA	(SIF)
	LDA	(SIF)
	BZR	3$
	LDI	A,#'s		; no: stop the simulator
	STA	(SIF)
	JMP	.
3$:	LDI	A,#'r
	STA	(SIF)
	LDA	(SIF)
	CPI	A,#0x0A		; LF -> ENTER
	BZR	4$
	LDI	A,#0x0D
4$:	STA	(STUBLAST)
	BCH	SCLOB

; key scan I
SKEYS:	LDI	A,#'f
	STA	(SIF)
	LDA	(SIF)
	BZS	SCLOB
	LDI	A,#0x20
	BCH	SCLOB

; one character display at cursor/6
SPUTC:	PSH	A
	LDA	(0x7875)	; column = cursor / 6
	LDI	XL,#0
1$:	CPI	A,#6
	BCR	2$
	SEC
	SBI	A,#6
	INC	XL
	BCH	1$
2$:	LDA	XL
	LDI	XH,#>STUBLCD
	REC
	ADI	A,#<STUBLCD
	STA	XL
	POP	A
	STA	(X)
	BCH	SCLOB

; n characters from the left: XL chars at (U)
SPUTSL:	LDA	XL
	STA	YL		; YL = count
	LDI	XH,#>STUBLCD
	LDI	XL,#<STUBLCD
1$:	LIN	U
	SIN	X
	DEC	YL
	BZR	1$
	BCH	SCLOB

; n characters at the cursor: A chars at (U)
SPUTN:	STA	YL		; YL = count
	LDA	(0x7875)	; X -> LCD at cursor / 6
	LDI	XL,#0
1$:	CPI	A,#6
	BCR	2$
	SEC
	SBI	A,#6
	INC	XL
	BCH	1$
2$:	LDA	XL
	LDI	XH,#>STUBLCD
	REC
	ADI	A,#<STUBLCD
	STA	XL
3$:	LIN	U
	SIN	X
	DEC	YL
	BZR	3$
	REC
	BCH	SCLOB

; graphic display: print {gfx dot=cursor pat=A}
SGCOL:	PSH	A
	LDI	XH,#>SGMSG1
	LDI	XL,#<SGMSG1
	SJP	SPRINT
	LDA	(0x7875)
	SJP	SHEX
	LDI	XH,#>SGMSG2
	LDI	XL,#<SGMSG2
	SJP	SPRINT
	POP	A
	SJP	SHEX
	LDI	A,#'}
	SJP	SPUT1
	BCH	SCLOB
SGMSG1:	.ascii	"{gfx dot="
	.db	0
SGMSG2:	.ascii	" pat="
	.db	0

; power off: print {power off}
SPOFF:	LDI	XH,#>SPMSG
	LDI	XL,#<SPMSG
	SJP	SPRINT
	BCH	SCLOB
SPMSG:	.ascii	"{power off}"
	.db	0

; SYSCALL test routine: A+1 X+1 Y+1 U+1, C=1
SCTEST:	INC	A
	INC	X
	INC	Y
	INC	U
	SEC
	RTN

; SPRINT -- print the 0-terminated string at X
SPRINT:	LIN	X
	BZS	1$
	SJP	SPUT1
	BCH	SPRINT
1$:	RTN
; SPUT1 -- print A
SPUT1:	PSH	A
	LDI	A,#'p
	STA	(SIF)
	POP	A
	STA	(SIF)
	RTN
; SHEX -- print A as 2 hex digits
SHEX:	PSH	A
	AEX
	SJP	SHEX1
	POP	A
SHEX1:	ANI	A,#0x0F
	CPI	A,#10
	BCR	1$
	ADI	A,#6		; C=1: +7
1$:	REC
	ADI	A,#0x30
	BCH	SPUT1

; destroy X, Y, U like a ROM routine may
SCLOB:	LDI	XH,#0xDE
	LDI	XL,#0xAD
	LDI	YH,#0xBE
	LDI	YL,#0xEF
	LDI	UH,#0xF8
	LDI	UL,#0x00
	RTN

	.org	0xD300
	JMP	SCTEST
	.org	R_KEYWAIT
	JMP	SKEYW
	.org	R_OFF
	JMP	SPOFF
	.org	R_KEYSCAN
	JMP	SKEYS
	.org	R_PUTN
	JMP	SPUTN
	.org	R_PUTSL
	JMP	SPUTSL
	.org	R_PUTC
	JMP	SPUTC
	.org	R_GCOL
	JMP	SGCOL
