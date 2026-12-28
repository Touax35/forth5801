; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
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
;   - After CR, the next output waits for ENTER, then
;     clears the line and starts at column 0, as
;     PRINT does in BASIC.  The last line stays as
;     the result.  The first key you type after program output
;     clears the line.  ENTER at the end of an input
;     line clears the line too.
;   - As in the RUN mode of BASIC, there is no "ok":
;     the output of a line stays visible as a result
;     until you start typing the next line, and a
;     line without output shows the > prompt.  A
;     space as the first key after a result puts
;     the result in the line first (see OPCOPY).
;     OUTBUF keeps the text of the LCD line for it.
;   - When the line is full, output that is NOT the
;     echo of a key waits for ENTER too.  0 MORE !
;     turns both waits off, as WAIT 0 in BASIC.
;     ON stops the program that waits (ONBREAK).
;   - KEY uses "key scan II" (E243H), which waits for
;     a key; codes are ASCII except the control keys,
;     see KEY.
;   - ACCEPT runs the line editor of BASIC itself (the
;     ROM main loop, with a key hook), so that typing,
;     the cursor, LEFT/RIGHT, INS/DEL, CL and the
;     scrolling of a long line are those of BASIC.
;     See ACCEPT and doc/pc1500-editor.md.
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
R_GETKEY =	0xE24A		; key scan II after its hook test
R_EDDISP =	0xCA7D		; BASIC main loop: PRGMDISP, then the keys
R_EDLOOP =	0xCA80		; BASIC main loop, after PRGMDISP
EDMODE	=	0x7880		; BASIC input mode (bit 6: a line is typed)
EDBUF	=	0x7BB0		; BASIC input buffer, 80 bytes, 0DH at the end
EDLEN	=	80
DISPBUF	=	0x7A08		; the 26 characters PRGMDISP put on the LCD
CURSP	=	0x787B		; low byte of the cursor cell in DISPBUF
CURSF	=	0x787C		; ROM cursor: bit 0 blink on, bit 7 phase
KHFLAG	=	0x79D4		; 55H: key scan II jumps to the hook
KHVEC	=	0x785B		; hook address, high byte first
SYSSTK	=	0x7800		; system stack 7800H-784FH
BASVAR	=	0x7880		; BASIC input and run state 7880H-789FH

	.macro	ROMCALL	adr
	PSH	Y
	PSH	U
	SJP	adr
	POP	U
	POP	Y
	.endm

COL:	.db	0		; current column 0..LCDW
OUTP:	.db	1		; the line holds program output
NLPEND:	.db	0		; a CR is pending
ECHO:	.db	0		; next EMIT echoes a key
KEYUP:	.db	0		; KEY? polls without a key, in a row
BLANKS:	.ascii	"                          "	; LCDW spaces
OUTBUF:	.ascii	"                          "	; the LCD line, as text

; CLRLINE -- blank the LCD line, COL = 0  (SJP)
CLRLINE:
	PSH	Y
	PSH	U
	LDI	UH,#>BLANKS
	LDI	UL,#<BLANKS
	LDI	XL,#LCDW
	SJP	R_PUTSL
	LDI	XH,#>OUTBUF	; and its text
	LDI	XL,#<OUTBUF
	LDI	UL,#LCDW
1$:	LDI	A,#0x20
	SIN	X
	DEC	UL
	BZR	1$
	POP	U
	POP	Y
	LDI	A,#0
	STA	(COL)
	RTN

; TERMINIT -- at the start: a blank LCD line, COL = 0.
;   The terminal variables are in the image, so a
;   second CALL finds those of the last session.  (SJP)
TERMINIT:
	LDI	A,#0
	STA	(NLPEND)
	STA	(OUTP)
	STA	(ECHO)
	STA	(KEYUP)
	STA	(CURSH)
	BCH	CLRLINE		; COL = 0, and its RTN

; OBADR -- X = OUTBUF + COL  (SJP), A is lost
OBADR:	LDI	A,#<OUTBUF
	REC
	ADC	(COL)
	STA	XL
	LDI	A,#>OUTBUF
	ADI	A,#0
	STA	XH
	RTN

; HOLDLN -- keep the line on the LCD until ENTER,
;   as PRINT does in BASIC, then clear it  (SJP)
;   MORE = 0: no wait, as after WAIT 0 in BASIC.
HOLDLN:	LDA	(MOREF)
	ORA	(MOREF+1)
	BZS	2$
1$:	ROMCALL	R_KEYWAIT
	CPI	A,#0x0D
	BZS	2$
	CPI	A,#0x0E		; ON: stop the program
	BZR	1$
	ANI	#(0xF00B),#0xFD	; reset PB7 (see KEY)
	SJP	CLRLINE
	LDA	(BRKXT)		; run the word in ONBREAK.  It does
	STA	XH		;  not return: the return addresses
	LDA	(BRKXT+1)	;  on S go when it resets RP
	STA	XL
	STX	P
2$:	SJP	CLRLINE
	RTN

; MKROOM -- make sure COL < LCDW  (SJP)
;   if the line is full: hold it, unless this is a
;   key echo, then clear it.
MKROOM:	LDA	(COL)
	CPI	A,#LCDW
	BCR	2$		; C=0: COL < LCDW, room left
	LDA	(ECHO)
	BZR	1$		; echo: no wait
	SJP	HOLDLN
	RTN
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
	PSH	A
	SJP	OBADR		; the text of the LCD line
	POP	A
	STA	(X)
	ROMCALL	R_PUTC
	LDA	(COL)
	INC	A
	STA	(COL)
	RTN

; PREOUT -- before displaying characters  (SJP)
;   key echo:  if the line holds program output,
;              clear it (the user starts a new line)
;   output:    after a pending CR, hold the line
;              until ENTER, then clear it (unless it
;              is empty)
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
	SJP	HOLDLN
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
	CPI	A,#0x20
	BZR	3$
	LDA	(ECHO)		; a space after a full line is
	BZR	2$		;  dropped: the one of . must
	LDA	(COL)		;  not hold the line
	CPI	A,#LCDW
	BCS	6$
2$:	LDI	A,#0x20
3$:	SJP	PUTCHR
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
; EMIT (pending CR, full line).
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
	LDA	(TRUN)
	INC	A
	STA	(TRUN)
	BCH	3$
4$:	SJP	SETCUR		; display it
	PSH	Y
	PSH	U
	SJP	OBADR		; the text of the LCD line
	LDA	XH
	STA	YH
	LDA	XL
	STA	YL
	LDA	(TADR)
	STA	XH
	LDA	(TADR+1)
	STA	XL
	LDA	(TRUN)
	STA	UL
5$:	LIN	X
	SIN	Y
	DEC	UL
	BZR	5$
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

;Z BREAK    i*x --      R: j*x --  show BREAK and
;Z                     return to the keyboard, as
;Z                     ON does in BASIC
	HEAD	0
	.db	5
	.ascii	"BREAK"
BREAK:	SJP	DOCOLON
	.dw	LIT,-1,XSQUOTE
	.db	5
	.ascii	"BREAK"
	.dw	QABORT,EXIT

;Z ONBREAK  -- a-addr   the xt that runs when ON
;Z                     stops output that waits for
;Z                     ENTER
; The word must not return (BREAK, or one that
; THROWs).  QUIT sets it to BREAK.
	HEAD	0
	.db	7
	.ascii	"ONBREAK"
ONBREAK: SJP	DOVAR
BRKXT:	.dw	BREAK

;Z LCD-LINE  -- c-addr u  the text of the LCD line,
;Z                     up to the current column
	HEAD	0
	.db	8
	.ascii	"LCD-LINE"
LCDLINE: LDI	XH,#>OUTBUF
	LDI	XL,#<OUTBUF
	PUSHX
	LDI	XH,#0
	LDA	(COL)
	STA	XL
	PUSHX
	NEXT

;Z MORE    -- a-addr   non-zero: output waits for
;Z                     ENTER before a new line
	HEAD	0
	.db	4
	.ascii	"MORE"
MORE:	SJP	DOVAR
MOREF:	.dw	1

;Z CARET   -- a-addr   non-zero: KEY shows _ at the
;Z                     column where the next key goes
; Only while a line is typed with EMIT (the line
; holds no program output, OUTP = 0) and there is
; room on it.  After output the next key clears the
; line, so KEY shows no cursor, as BASIC does.
	HEAD	0
	.db	5
	.ascii	"CARET"
CARET:	SJP	DOVAR
CARETF:	.dw	1

;Z EXITKEYS -- a-addr   0, or the address of a
;Z                     counted list of key codes that
;Z                     end ACCEPT, as ENTER does
; A control key in the list always ends ACCEPT.  A
; character ends it only as the first key of a line:
; later, it is text.  The line typed so far is
; returned, and stays in 7BB0H as the last line.
	HEAD	0
	.db	8
	.ascii	"EXITKEYS"
EXITKEYS: SJP	DOVAR
EXITK:	.dw	0

;Z ENDKEY  -- a-addr   the key that ended ACCEPT
;Z                     (0DH = ENTER)
	HEAD	0
	.db	6
	.ascii	"ENDKEY"
ENDKEY:	SJP	DOVAR
ENDK:	.dw	0

;Z RESULT  -- a-addr   LCD column where the result
;Z                     starts, for a space as the
;Z                     first key of ACCEPT (OPCOPY)
; A program that shows something to the left of the
; result sets it.  26 = there is no result.
	HEAD	0
	.db	6
	.ascii	"RESULT"
RESULT:	SJP	DOVAR
RESCOL:	.dw	0
CURSH:	.db	0		; the _ is on the LCD

; CURON -- draw _ at COL for KEY, if CARET asks  (SJP)
CURON:	LDA	(CARETF)
	ORA	(CARETF+1)
	BZS	9$
	LDA	(OUTP)
	BZR	9$
	LDA	(COL)
	CPI	A,#LCDW
	BCS	9$		; C=1: no room
	SJP	SETCUR
	LDI	A,#0x5F
	ROMCALL	R_PUTC
	LDI	A,#1
	STA	(CURSH)
9$:	RTN

; CUROFF -- take the _ of CURON away  (SJP)
CUROFF:	LDA	(CURSH)
	BZS	9$
	LDI	A,#0
	STA	(CURSH)
	SJP	SETCUR
	LDI	A,#0x20
	ROMCALL	R_PUTC
9$:	RTN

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
KEY:	ANI	(CURSF),#0x7E	; no ROM blink cursor
	SJP	CURON
	ROMCALL	R_KEYWAIT
	PSH	A
	SJP	CUROFF
	POP	A
	CPI	A,#0x0E		; ON key
	BZR	1$
	ANI	#(0xF00B),#0xFD	; reset PB7
	BCH	5$
1$:	CPI	A,#0x08		; LEFT (BS): echoed by EMIT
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

;C ACCEPT  c-addr +n -- +n'  get a line from the keyboard
; The line is typed in the BASIC line editor: ACCEPT
; jumps into the BASIC main loop (CA80H, just after
; it has drawn the line) with a key hook on (79D4H =
; 55H, address at 785BH).  Key scan II then calls
; KHOOK for each key.  KHOOK reads the key with the
; rest of key scan II (E24AH) and gives the edit keys
; back to the ROM, which edits the buffer 7BB0H and
; draws it with the cursor and the scroll window.
; On ENTER, KHOOK does not go back: it takes the
; line from 7BB0H, clears the LCD and returns to
; Forth.  The keys of EXITKEYS do the same, and
; ENDKEY tells which key it was.  So the output of
; the line starts on a blank LCD.
; After output, the loop starts in the mode BASIC
; has after it shows a result (7880H = 20H): the LCD
; keeps the output, the first character starts a new
; line (but see OPCOPY), and LEFT or RIGHT bring back
; the last line.  After a line without output, it
; starts as BASIC does after CLEAR: the line is ">"
; (7880H = 00H).
; At most EDLEN (80) characters, as in BASIC.
	HEAD	0
	.db	6
	.ascii	"ACCEPT"
ACCEPT:	POPX			; +n, at most EDLEN
	LDA	XH
	BZR	1$
	LDA	XL
	CPI	A,#EDLEN+1
	BCR	2$		; C=0: +n <= EDLEN
1$:	LDI	A,#EDLEN
2$:	STA	(ACMAX)
	POPX			; c-addr
	LDA	XH
	STA	(ACADR)
	LDA	XL
	STA	(ACADR+1)
	LDA	YH		; keep IP, PSP and RSP
	STA	(ACSAVY)
	LDA	YL
	STA	(ACSAVY+1)
	LDA	UH
	STA	(ACSAVU)
	LDA	UL
	STA	(ACSAVU+1)
	LDX	S
	LDA	XH
	STA	(ACSAVS)
	LDA	XL
	STA	(ACSAVS+1)
	LDA	(KHFLAG)	; key hook on, keep the old one
	STA	(OLDHF)
	LDA	(KHVEC)
	STA	(OLDHV)
	LDA	(KHVEC+1)
	STA	(OLDHV+1)
	LDI	A,#>KHOOK
	STA	(KHVEC)
	LDI	A,#<KHOOK
	STA	(KHVEC+1)
	LDI	A,#0x55
	STA	(KHFLAG)
	ANI	(CURSF),#0x7E	; no blink left from before
	LDA	(OUTP)
	BZS	4$		; no output: the > prompt
	LDI	A,#0x20		; "a result is shown"
	STA	(EDMODE)
	LDI	YH,#>EDBUF	; Y = just after the 0DH at the
	LDI	YL,#<EDBUF	;  end of the last line, as after
3$:	LIN	Y		;  BASIC has run a line
	CPI	A,#0x0D
	BZR	3$
	JMP	R_EDLOOP
4$:	LDI	YH,#>EDBUF	; as BASIC after a statement
	LDI	YL,#<EDBUF	;  without output: the line is
	LDI	A,#0x3E		;  ">", mode 00H, and the loop
	SIN	Y		;  draws it
	LDI	UL,#EDLEN-1
5$:	LDI	A,#0x0D
	SIN	Y
	DEC	UL
	BZR	5$
	LDI	A,#0
	STA	(EDMODE)
	LDI	YH,#>EDBUF	; Y ran to 7C00H: the cursor
	LDI	YL,#<EDBUF+1	;  after the >
	JMP	R_EDDISP

; KHOOK -- the key hook.  Key scan II jumps here
;   (interrupts off, PV from bit 0 of the address,
;   so the address is even), on the system stack.
;   Without a hook, key scan II leaves interrupts
;   on, so KHOOK turns them on again before GETKEY.
;   Returns the key to the ROM, as key scan II does.
	.even
KHOOK:	LDA	(OLDHF)		; read the key: through the old
	CPI	A,#0x55		;  hook if there was one
	BZR	1$
	SJP	KCHAIN
	BCH	2$
1$:	SIE			; as key scan II without a hook
	SJP	R_GETKEY
2$:	STA	(KHKEY)
	TTA
	STA	(KHFLG)
	LDA	(KHKEY)
	CPI	A,#0x0D
	BZR	7$
	JMP	KENTER
7$:	LDA	(EXITK)		; a key of the EXITKEYS list?
	STA	XH
	LDA	(EXITK+1)
	STA	XL
	ORA	(EXITK)
	BZS	9$		; no list
	LDA	(KHKEY)
	CPI	A,#0x20
	BCR	8$		; C=0: a control key
	BII	(EDMODE),#0x40
	BZR	9$		; a line is typed: text
8$:	LIN	X		; count
	STA	(KXCNT)
10$:	LDA	(KXCNT)
	BZS	9$
	DEC	A
	STA	(KXCNT)
	LIN	X
	CPA	(KHKEY)
	BZR	10$
	JMP	KENTER		; yes: end as ENTER does
9$:	LDA	(KHKEY)
	CPI	A,#0x20		; characters
	BCS	5$
	LDI	XH,#>KHPASS	; control keys that the ROM gets
	LDI	XL,#<KHPASS
3$:	LIN	X
	CPI	A,#0
	BZS	KHOOK		; not in the list: drop it
	CPA	(KHKEY)
	BZR	3$
	BCH	6$
5$:	BII	(EDMODE),#0x40	; first character after a result:
	BZR	6$		;  not BASIC's "go on with the
	BII	(EDMODE),#0x20	;  result" but Forth's
	BZS	6$
	ANI	(EDMODE),#0xDF
	SJP	OPCOPY
6$:	LDA	(KHFLG)
	ATT
	LDA	(KHKEY)
	RTN
KHPASS:	.db	0x01,0x02,0x08,0x0C,0x0E,0x18,0x1C,0x1D,0
				; SHIFT SML LEFT RIGHT ON CL INS DEL

; OPCOPY -- the first key after a result.  If it is
;   a space, put the result in the line first, as
;   BASIC does with an operator (CE5DH): the text of
;   the LCD line, from the column in RESULT, without
;   the spaces at its start and end.  Then the line
;   is typed (7880H = 40H) and Y is the cursor, after the result, where the ROM
;   puts the space.  Any other key (an operator too)
;   leaves Y alone: it starts a new line.  (SJP)
OPCOPY:	LDA	(KHKEY)
	CPI	A,#0x20
	BZR	9$		; not a space
	LDI	A,#0xFF		; OBS = first non-space, or FFH
	STA	(OBS)
	LDI	A,#0		; OBE = after the last non-space
	STA	(OBE)
	LDA	(RESCOL+1)	; from the column in RESULT
	STA	(OBI)
	LDI	A,#<OUTBUF
	REC
	ADC	(OBI)
	STA	XL
	LDI	A,#>OUTBUF
	ADI	A,#0
	STA	XH
2$:	LDA	(OBI)
	CPA	(COL)
	BCS	4$		; C=1: OBI >= COL
	LIN	X
	CPI	A,#0x20
	BZS	3$
	LDA	(OBS)
	CPI	A,#0xFF
	BZR	21$
	LDA	(OBI)
	STA	(OBS)
21$:	LDA	(OBI)
	INC	A
	STA	(OBE)
3$:	LDA	(OBI)
	INC	A
	STA	(OBI)
	BCH	2$
4$:	LDA	(OBS)
	CPI	A,#0xFF
	BZS	9$		; no result on the LCD
	LDI	YH,#>EDBUF	; an empty line
	LDI	YL,#<EDBUF
	LDI	UL,#EDLEN
5$:	LDI	A,#0x0D
	SIN	Y
	DEC	UL
	BZR	5$
	LDA	(COL)		; X = OUTBUF + OBS
	PSH	A
	LDA	(OBS)
	STA	(COL)
	SJP	OBADR
	POP	A
	STA	(COL)
	LDA	(OBE)		; UL = OBE - OBS
	SEC
	SBC	(OBS)
	STA	UL
	LDI	YH,#>EDBUF	; Y ran to 7C00H
	LDI	YL,#<EDBUF
6$:	LIN	X		; the result
	SIN	Y
	DEC	UL
	BZR	6$
	LDI	A,#0x40		; a line is typed
	STA	(EDMODE)
9$:	RTN
OBS:	.db	0
OBE:	.db	0
OBI:	.db	0

; KCHAIN -- call the old hook as key scan II does
KCHAIN:	LDA	(OLDHV)
	STA	XH
	LDA	(OLDHV+1)
	STA	XL
	RPV
	SHR			; bit 0 of the address: PV
	BCR	1$
	SPV
1$:	STX	P

; KENTER -- ENTER, or a key of EXITKEYS: back to
;   Forth with the line
KENTER:	LDA	(KHKEY)
	STA	(ENDK+1)
	LDA	(OLDHF)		; the old hook back
	STA	(KHFLAG)
	LDA	(OLDHV)
	STA	(KHVEC)
	LDA	(OLDHV+1)
	STA	(KHVEC+1)
	ANI	(CURSF),#0x7E	; no blinking cursor
	LDA	(ACSAVS)	; Forth RSP back
	STA	XH
	LDA	(ACSAVS+1)
	STA	XL
	STX	S
	SIE
	LDI	A,#0		; copy the line, if one is typed
	STA	(ACCNT)
	BII	(EDMODE),#0x40
	BZS	2$		; none: an empty line
	LDI	YH,#>EDBUF
	LDI	YL,#<EDBUF
	LDA	(ACADR)
	STA	UH
	LDA	(ACADR+1)
	STA	UL
1$:	LDA	(ACCNT)
	CPA	(ACMAX)
	BZS	2$
	LIN	Y
	CPI	A,#0x0D
	BZS	2$
	SIN	U
	LDA	(ACCNT)
	INC	A
	STA	(ACCNT)
	BCH	1$
2$:	SJP	CLRLINE		; ENTER clears the LCD: the output
	LDI	A,#0		;  of the line starts at column 0
	STA	(OUTP)
	STA	(NLPEND)
	STA	(ECHO)
	LDA	(ACSAVY)	; Forth IP and PSP back
	STA	YH
	LDA	(ACSAVY+1)
	STA	YL
	LDA	(ACSAVU)
	STA	UH
	LDA	(ACSAVU+1)
	STA	UL
	LDI	XH,#0		; push the count
	LDA	(ACCNT)
	STA	XL
	PUSHX
	NEXT
ACADR:	.dw	0
ACMAX:	.db	0
ACCNT:	.db	0
ACSAVS:	.dw	0
ACSAVY:	.dw	0
ACSAVU:	.dw	0
OLDHF:	.db	0
OLDHV:	.dw	0
KHKEY:	.db	0
KHFLG:	.db	0
KXCNT:	.db	0

; BASSAVE -- at the start: keep the BASIC state that
;   the editor loop changes, for BYE, and start with
;   an empty last line  (SJP)
BASSAVE:
	LDI	XH,#>SYSSTK
	LDI	XL,#<SYSSTK
	LDI	YH,#>BASSV
	LDI	YL,#<BASSV
	SJP	BASCOPY
	LDI	A,#0x0D
	STA	(EDBUF)
	RTN

; BASCOPY -- copy the three BASIC areas, from X
;   (7800H) to Y (BASSV)  (SJP)
BASCOPY:
	LDI	A,#0x50		; system stack 7800H-784FH
	SJP	BLKCPY
	LDI	XL,#<BASVAR	; 7880H-789FH
	LDI	A,#0x20
	SJP	BLKCPY
	LDI	XH,#>EDBUF	; 7BB0H-7BFFH
	LDI	XL,#<EDBUF
	LDI	A,#EDLEN
;	SJP	BLKCPY, RTN

; BLKCPY -- copy A bytes (1-255) from X to Y  (SJP)
BLKCPY:	STA	UL
1$:	TIN
	DEC	UL
	BZR	1$
	RTN

; BASREST -- put the BASIC state back  (SJP)
BASREST:
	LDI	XH,#>BASSV
	LDI	XL,#<BASSV
	LDI	YH,#>SYSSTK
	LDI	YL,#<SYSSTK
	LDI	A,#0x50
	SJP	BLKCPY
	LDI	YL,#<BASVAR
	LDI	A,#0x20
	SJP	BLKCPY
	LDI	YH,#>EDBUF
	LDI	YL,#<EDBUF
	LDI	A,#EDLEN
	BCH	BLKCPY
BASSV:	.ds	0x50+0x20+EDLEN

;X BYE     i*x --    return to BASIC
; Forth is started with CALL from BASIC; RESET
; saved that S in ENTRYS, and the BASIC state
; (BASSAVE).
	HEAD	0
	.db	3
	.ascii	"BYE"
BYE:	SJP	BASREST
	.ifdef	BASPROG
	SJP	BASNEW
	.endif
	LDA	(ENTRYS)
	STA	XH
	LDA	(ENTRYS+1)
	STA	XL
	STX	S
	RTN
ENTRYS:	.dw	0

	.ifdef	BASPROG
; BASNEW -- if the BASIC program starts below 4000H,
;   in the RAM of Forth, give BASIC an empty program,
;   as NEW does, but with no RAM check.  It is at
;   BASPROG, or, when the dictionary reaches that
;   page, in the page above HERE (forthsh).
;   On a board whose system RAM starts at 0 the
;   pointer is 0000H, and NEW would write on the
;   kernel.  A program that is elsewhere stays.  (SJP)
BASNEW:	LDA	(PRGST)
	CPI	A,#0x40
	BCS	9$		; C=1: at 4000H or above
	LDA	(EM-0x200+8)	; HERE, high byte (DP)
	INC	A
	CPI	A,#>BASPROG
	BCS	1$		; C=1: HERE is above BASPROG
	LDI	A,#>BASPROG
1$:	STA	(PRGST)
	STA	(PRGEND)
	STA	(PRGEDT)
	STA	XH
	LDI	A,#<BASPROG
	STA	XL
	STA	(PRGST+1)
	STA	(PRGEND+1)
	STA	(PRGEDT+1)
	LDI	A,#0xFF		; end of the program
	STA	(X)
9$:	RTN
PRGST	=	0x7865		; BASIC program: start
PRGEND	=	0x7867		;   end
PRGEDT	=	0x7869		;   edit position
	.endif
