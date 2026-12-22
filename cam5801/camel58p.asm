; ===============================================
; CAMEL58P.ASM: Terminal I/O for the Sharp PC-1500
;   keyboard and 26-character LCD, through the
;   PC-1500 system ROM (Technical Reference Manual
;   section 5-4).  Included from camel58.asm when
;   PC1500 is defined (instead of camel58i.asm).
;
; The LCD as a one-line terminal:
;   - EMIT prints at the current column (COL, 0..26)
;     with "one character display" (ED57H), keeping
;     the ROM cursor pointer (7875H) = COL*6.
;   - Program output never clears the line by
;     itself: after CR it goes on after a space.
;     The first key you type after program output
;     clears the line.  So the input line, its
;     result and "ok" stay visible until you start
;     typing the next line.
;   - When the line is full, output that is NOT the
;     echo of a key waits for a key first if MORE is
;     non-zero ("more" pause), then clears the line.
;   - KEY uses "key scan II" (E243H), which waits for
;     a key; codes are ASCII except the control keys,
;     see KEY.
; ROM routines may change X, Y, U: every call goes
; through ROMCALL, which saves IP (Y) and PSP (U).
; ===============================================

R_KEYWAIT =	0xE243		; key scan II: wait, A = key code
R_KEYSCAN =	0xE42C		; key scan I: A = key held, 0 if none
R_PUTC	=	0xED57		; one char at cursor, cursor kept
R_PUTSL	=	0xED3B		; XL chars at U from the left
R_PUTN	=	0xED00		; A chars at U, at the cursor
R_GCOL	=	0xEDEF		; graphic display: A = dot column
R_OFF	=	0xE33F		; auto power-off
CURSOR	=	0x7875		; ROM cursor pointer (dots: col*6)
KEYST	=	0x7B0E		; ROM key state: bit 0 = a key is still down
KUPMAX	=	8		; KEY? polls without a key = key released
LCDW	=	26		; LCD width in characters

	.macro	ROMCALL	adr
	PSH	Y
	PSH	U
	SJP	adr
	POP	U
	POP	Y
	.endm

COL:	.db	0		; current column 0..LCDW
LASTC:	.db	0		; last character displayed
OUTP:	.db	1		; the line holds program output
NLPEND:	.db	0		; a CR is pending
ECHO:	.db	0		; next EMIT echoes a key
KEYUP:	.db	0		; KEY? polls without a key, in a row
BLANKS:	.ascii	"                          "	; LCDW spaces

; CLRLINE -- blank the LCD line, COL = 0  (SJP)
CLRLINE:
	PSH	Y
	PSH	U
	LDI	UH,#>BLANKS
	LDI	UL,#<BLANKS
	LDI	XL,#LCDW
	SJP	R_PUTSL
	POP	U
	POP	Y
	LDI	A,#0
	STA	(COL)
	RTN

; MKROOM -- make sure COL < LCDW  (SJP)
;   if the line is full: "more" pause unless this
;   is a key echo or MORE is 0, then clear the line.
MKROOM:	LDA	(COL)
	CPI	A,#LCDW
	BCR	2$		; C=0: COL < LCDW, room left
	LDA	(ECHO)
	BZR	1$		; echo: no pause
	LDA	(MOREF+1)
	BZS	1$		; MORE off: no pause
	ROMCALL	R_KEYWAIT	; wait for any key
1$:	SJP	CLRLINE
2$:	RTN

; SETCUR -- ROM cursor pointer = COL*6  (SJP)
SETCUR:	LDA	(COL)
	SHL
	STA	XL		; XL = COL*2
	SHL			; A  = COL*4
	REC
	ADC	XL		; A  = COL*6
	STA	(CURSOR)
	RTN

; PUTCHR -- display A at COL, COL+1  (SJP)
PUTCHR:	PSH	A
	SJP	MKROOM
	SJP	SETCUR
	POP	A
	STA	(LASTC)
	ROMCALL	R_PUTC
	LDA	(COL)
	INC	A
	STA	(COL)
	RTN

; PREOUT -- before displaying characters  (SJP)
;   key echo:  if the line holds program output,
;              clear it (the user starts a new line)
;   output:    after a pending CR, go on after a
;              space (unless at column 0 or after
;              a space)
PREOUT:	LDA	(ECHO)
	BZS	2$
	LDA	(OUTP)
	BZS	9$
	SJP	CLRLINE
	LDI	A,#0
	STA	(OUTP)
	STA	(NLPEND)
	RTN
2$:	LDI	A,#1
	STA	(OUTP)
	LDA	(NLPEND)
	BZS	9$
	LDI	A,#0
	STA	(NLPEND)
	LDA	(COL)
	BZS	9$
	LDA	(LASTC)
	CPI	A,#0x20
	BZS	9$
	LDI	A,#0x20
	SJP	PUTCHR
9$:	RTN

; EMITA -- EMIT the character in A  (SJP)
EMITA:	CPI	A,#0x0D		; CR or LF: pending new line
	BZS	EMITNL
	CPI	A,#0x0A
	BZS	EMITNL
	PSH	A
	SJP	PREOUT
	POP	A
	CPI	A,#0x08		; backspace
	BZS	5$
	SJP	PUTCHR
	BCH	6$
5$:	LDA	(COL)		; BS: one column back, blank it
	BZS	6$
	DEC	A
	STA	(COL)
	LDI	A,#0x20
	SJP	PUTCHR
	LDA	(COL)
	DEC	A
	STA	(COL)
6$:	LDI	A,#0
	STA	(ECHO)
	RTN
EMITNL:	LDI	A,#1
	STA	(NLPEND)
	RTN

;C EMIT     c --    output character to the LCD
	HEAD	0
	.db	4
	.ascii	"EMIT"
EMIT:	INC	U
	LIN	U		; char, drop it
	SJP	EMITA
	NEXT

;C CR      --               start a new line
	HEAD	0
	.db	2
	.ascii	"CR"
CR:	LDI	A,#1
	STA	(NLPEND)
	NEXT

;C TYPE    c-addr u --      type a string
; Runs of printable characters are displayed with
; the ROM "n character display" (ED00H), at most up
; to the end of the LCD line per call; control
; characters go through EMIT.  Same line rules as
; EMIT (pending CR, "more" pause).
	HEAD	0
	.db	4
	.ascii	"TYPE"
TYPE:	POPX			; count
	LDA	XH
	STA	(TCNT)
	LDA	XL
	STA	(TCNT+1)
	POPX			; address
	LDA	XH
	STA	(TADR)
	LDA	XL
	STA	(TADR+1)
	LDI	A,#0		; program output, not an echo
	STA	(ECHO)
TY1:	LDA	(TCNT)		; while count <> 0
	ORA	(TCNT+1)
	BZR	TY2
	NEXT
TY2:	LDA	(TADR)
	STA	XH
	LDA	(TADR+1)
	STA	XL
	LDA	(X)		; next character
	CPI	A,#0x20
	BCR	TYCTL		; < 20H: control
	CPI	A,#0x7F
	BCS	TYCTL		; >= 7FH: through EMIT too
	SJP	PREOUT		; a run of printable chars
	SJP	MKROOM
	SEC			; TLIM = min(LCDW-COL, count)
	LDI	A,#LCDW
	SBC	(COL)
	STA	(TLIM)
	LDA	(TCNT)
	BZR	2$
	LDA	(TCNT+1)
	CPA	(TLIM)
	BCS	2$
	STA	(TLIM)
2$:	LDA	(TADR)		; TRUN = length of the run
	STA	XH
	LDA	(TADR+1)
	STA	XL
	LDI	A,#0
	STA	(TRUN)
3$:	LDA	(TRUN)
	CPA	(TLIM)
	BZS	4$
	LIN	X
	CPI	A,#0x20
	BCR	4$
	CPI	A,#0x7F
	BCS	4$
	STA	(LASTC)
	LDA	(TRUN)
	INC	A
	STA	(TRUN)
	BCH	3$
4$:	SJP	SETCUR		; display it
	PSH	Y
	PSH	U
	LDA	(TADR)
	STA	UH
	LDA	(TADR+1)
	STA	UL
	LDA	(TRUN)
	SJP	R_PUTN
	POP	U
	POP	Y
	LDA	(COL)		; COL += TRUN
	REC
	ADC	(TRUN)
	STA	(COL)
	LDA	(TADR+1)	; TADR += TRUN
	REC
	ADC	(TRUN)
	STA	(TADR+1)
	LDA	(TADR)
	ADI	A,#0
	STA	(TADR)
	LDA	(TCNT+1)	; TCNT -= TRUN
	SEC
	SBC	(TRUN)
	STA	(TCNT+1)
	LDA	(TCNT)
	SBI	A,#0
	STA	(TCNT)
	JMP	TY1
TYCTL:	SJP	EMITA		; control character
	LDA	(TADR+1)	; TADR += 1
	REC
	ADI	A,#1
	STA	(TADR+1)
	LDA	(TADR)
	ADI	A,#0
	STA	(TADR)
	LDA	(TCNT+1)	; TCNT -= 1
	SEC
	SBI	A,#1
	STA	(TCNT+1)
	LDA	(TCNT)
	SBI	A,#0
	STA	(TCNT)
	JMP	TY1
TADR:	.dw	0
TCNT:	.dw	0
TLIM:	.db	0
TRUN:	.db	0

;X PAGE    --          clear the LCD
	HEAD	0
	.db	4
	.ascii	"PAGE"
PAGE:	SJP	CLRLINE
	LDI	A,#0
	STA	(NLPEND)
	STA	(OUTP)
	STA	(ECHO)
	NEXT

;X AT-XY   x y --      move to column x (y ignored:
;X                     the LCD has one line)
	HEAD	0
	.db	5
	.ascii	"AT-XY"
ATXY:	INC	U		; drop y
	INC	U
	INC	U
	LIN	U		; x (low byte)
	CPI	A,#LCDW+1
	BCR	1$
	LDI	A,#LCDW
1$:	STA	(COL)
	LDI	A,#0
	STA	(NLPEND)
	LDI	A,#1
	STA	(OUTP)
	NEXT

;Z LCD-COL  pattern dot --  draw one 7-dot column
;Z                     at dot position 0..155 (ROM
;Z                     graphic display, EDEFH)
	HEAD	0
	.db	7
	.ascii	"LCD-COL"
LCDCOL:	INC	U
	LIN	U		; dot position
	STA	(CURSOR)
	INC	U
	LIN	U		; pattern
	ROMCALL	R_GCOL
	NEXT

;Z POWER-OFF  --       ROM auto power-off (E33FH);
;Z                     after ON and a key, go on
;Z                     with a blank LCD line
	HEAD	0
	.db	9
	.ascii	"POWER-OFF"
POWEROFF:
	ROMCALL	R_OFF
	SJP	CLRLINE		; start again on a blank line
	LDI	A,#0
	STA	(NLPEND)
	STA	(ECHO)
	STA	(OUTP)
	NEXT

;Z SYSCALL  a x y u addr -- a' x' y' u' flags
;Z                     call machine code (e.g. a
;Z                     ROM routine) at addr with
;Z                     A=a X=x Y=y U=u; flags = T
;Z                     (bit 0 C, 2 Z, 3 V, 4 H)
; The call goes through SCJMP, a JMP whose operand
; is patched: the kernel must be in RAM.
	HEAD	0
	.db	7
	.ascii	"SYSCALL"
SYSCALL:
	POPX			; addr -> JMP operand
	LDA	XH
	STA	(SCJMP+1)
	LDA	XL
	STA	(SCJMP+2)
	POPX			; u
	LDA	XH
	STA	(SCU)
	LDA	XL
	STA	(SCU+1)
	POPX			; y
	LDA	XH
	STA	(SCY)
	LDA	XL
	STA	(SCY+1)
	POPX			; x
	LDA	XH
	STA	(SCX)
	LDA	XL
	STA	(SCX+1)
	POPX			; a
	LDA	XL
	STA	(SCA)
	PSH	Y		; save IP and PSP
	PSH	U
	LDA	(SCU)
	STA	UH
	LDA	(SCU+1)
	STA	UL
	LDA	(SCY)
	STA	YH
	LDA	(SCY+1)
	STA	YL
	LDA	(SCX)
	STA	XH
	LDA	(SCX+1)
	STA	XL
	LDA	(SCA)
	SJP	SCJMP
	STA	(SCA)		; results
	TTA
	STA	(SCT)
	LDA	XH
	STA	(SCX)
	LDA	XL
	STA	(SCX+1)
	LDA	YH
	STA	(SCY)
	LDA	YL
	STA	(SCY+1)
	LDA	UH
	STA	(SCU)
	LDA	UL
	STA	(SCU+1)
	POP	U
	POP	Y
	LDI	XH,#0		; push a'
	LDA	(SCA)
	STA	XL
	PUSHX
	LDA	(SCX)		; x'
	STA	XH
	LDA	(SCX+1)
	STA	XL
	PUSHX
	LDA	(SCY)		; y'
	STA	XH
	LDA	(SCY+1)
	STA	XL
	PUSHX
	LDA	(SCU)		; u'
	STA	XH
	LDA	(SCU+1)
	STA	XL
	PUSHX
	LDI	XH,#0		; flags
	LDA	(SCT)
	STA	XL
	PUSHX
	NEXT
SCJMP:	JMP	0
SCA:	.db	0
SCT:	.db	0
SCX:	.dw	0
SCY:	.dw	0
SCU:	.dw	0

;Z MORE    -- a-addr   non-zero: pause when the
;Z                     LCD line fills with output
	HEAD	0
	.db	4
	.ascii	"MORE"
MORE:	SJP	DOVAR
MOREF:	.dw	1

;X KEY?     -- f    return true if a key is held
; Key scan II keeps "a key is still down" in KEYST
; and clears it itself; key scan I does not.  When
; a key goes up while a program polls KEY?, the bit
; stays set, and key scan II then takes the next key
; for the old one and drops it.  So KEY? clears the
; bit after KUPMAX polls in a row without a key (a
; count, so that contact bounce is not a release).
	HEAD	0
	.db	4
	.ascii	"KEY?"
QUERYKEY:
	ROMCALL	R_KEYSCAN
	DEC	U
	DEC	U
	CPI	A,#0
	BZS	2$
	LDI	A,#0		; a key is held
	STA	(KEYUP)
	LDI	A,#0xFF
	BCH	1$
2$:	LDA	(KEYUP)
	INC	A
	CPI	A,#KUPMAX
	BCR	3$		; C=0: not yet
	ANI	(KEYST),#0xFE	; the last key is up
	LDI	A,#0
3$:	STA	(KEYUP)
	LDI	A,#0
1$:	STA	(U)
	INC	U
	STA	(U)
	DEC	U
	NEXT

;C KEY      -- c    get character from keyboard
; Every code of key scan II (E243H) reaches Forth
; unchanged (manual 4-4, key code chart): ASCII for
; letters, digits, space and ( ) * + - . / =;
; ENTER = 0DH (CR) and the left arrow = 08H (BS)
; match ACCEPT; the control keys (SHIFT 01, SML 02,
; up 0A, down 0B, right 0C, ON 0E, OFF 0F, F1-F6
; 11-16, CL 18, RCL 19, DEF 1B, MODE 1F) are
; returned with their own codes.  ON sets PB7 of
; the LH5810 IF register (#F00BH), and key scan II
; returns 0EH until it is reset: KEY resets it.
; Only printable keys and BS set the echo flag.
	HEAD	0
	.db	3
	.ascii	"KEY"
KEY:	ROMCALL	R_KEYWAIT
	CPI	A,#0x0E		; ON key
	BZR	1$
	ANI	#(0xF00B),#0xFD	; reset PB7
	BCH	5$
1$:	CPI	A,#0x08		; BS: echoed by ACCEPT
	BZS	4$
	CPI	A,#0x20		; other control keys: no echo
	BCR	5$
	CPI	A,#0x7F
	BCS	5$
4$:	PSH	A		; the next EMIT is then
	LDI	A,#1		;  the echo of this key
	STA	(ECHO)
	POP	A
5$:	DEC	U
	SDE	U
	LDI	A,#0
	STA	(U)
	STA	(KEYUP)
	NEXT

;X BYE     i*x --    return to BASIC
; Forth is started with CALL from BASIC; RESET
; saved that S in ENTRYS.
	HEAD	0
	.db	3
	.ascii	"BYE"
BYE:	LDA	(ENTRYS)
	STA	XH
	LDA	(ENTRYS+1)
	STA	XL
	STX	S
	RTN
ENTRYS:	.dw	0
