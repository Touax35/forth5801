# Word reference

Each entry gives the format of the word, its purpose, remarks and an example. In a stack picture, the items before `--` are what the word takes, and the items after it are what it leaves. The top of the stack is at the right. In an example, a line that starts with `>` is what you type. The other lines are what Forth writes on the simulator.

## Stack words

These words move items on the data stack. In the examples, `.S` shows the stack without changing it.

### DUP and ?DUP

Format:

```forth
DUP ( x -- x x )
?DUP ( x -- 0 | x x )
```

Purpose: DUP copies the top item. ?DUP copies it only if it is not 0.

Remarks: Use ?DUP before IF when only the true branch needs the value.

Example:

```
> 5 DUP .S
5 5
> 0 ?DUP .S
5 5 0
```

### DROP and 2DROP

Format:

```forth
DROP ( x -- )
2DROP ( x1 x2 -- )
```

Purpose: To remove one item or two items.

Example:

```
> 1 2 3 4 DROP .S
1 2 3
> 2DROP .S
1
```

### SWAP, OVER and ROT

Format:

```forth
SWAP ( x1 x2 -- x2 x1 )
OVER ( x1 x2 -- x1 x2 x1 )
ROT ( x1 x2 x3 -- x2 x3 x1 )
```

Purpose: SWAP exchanges the two top items. OVER copies the second item to the top. ROT brings the third item to the top.

Example:

```
> 1 2 SWAP .S
2 1
> 1 2 OVER .S
2 1 1 2 1
> 1 2 3 ROT .S
2 1 1 2 1 2 3 1
```

### NIP and TUCK

Format:

```forth
NIP ( x1 x2 -- x2 )
TUCK ( x1 x2 -- x2 x1 x2 )
```

Purpose: NIP removes the second item. TUCK copies the top item under the second one.

Example:

```
> 1 2 NIP .S
2
> 1 2 TUCK .S
2 2 1 2
```

### 2DUP, 2SWAP and 2OVER

Format:

```forth
2DUP ( x1 x2 -- x1 x2 x1 x2 )
2SWAP ( x1 x2 x3 x4 -- x3 x4 x1 x2 )
2OVER ( x1 x2 x3 x4 -- x1 x2 x3 x4 x1 x2 )
```

Purpose: The same as DUP, SWAP and OVER, for pairs of items.

Example:

```
> 1 2 2DUP .S
1 2 1 2
> 1 2 3 4 2SWAP .S
1 2 1 2 3 4 1 2
> 1 2 3 4 2OVER .S
1 2 1 2 3 4 1 2 1 2 3 4 1 2
```

### DEPTH and .S

Format:

```forth
DEPTH ( -- n )
.S ( -- )
```

Purpose: DEPTH gives the number of items. .S shows all items, the top item last.

Example:

```
> 7 8 9 DEPTH .
3
> .S
7 8 9
```

### >R, R> and R@

Format:

```forth
>R ( x -- ) ( R: -- x )
R> ( -- x ) ( R: x -- )
R@ ( -- x ) ( R: x -- x )
```

Purpose: To keep an item on the return stack for a short time.

Remarks: Use these words only inside a definition. Each >R needs an R> in the same definition, before EXIT. Outside a definition, >R gives ERR-EMTY, R@ gives a number that has no meaning, and R> damages the system.

Example:

```
> : T ( a b -- a+1 b ) >R 1+ R> ;
> 4 9 T . .
9 5
```

## Arithmetic

A number is a cell of 16 bits. Signed numbers go from -32768 to 32767, unsigned numbers from 0 to 65535. The kernel does not report an overflow.

### +, -, * and /

Format:

```forth
+ ( n1 n2 -- n3 )
- ( n1 n2 -- n3 )
* ( n1 n2 -- n3 )
/ ( n1 n2 -- n3 )
```

Purpose: Addition, subtraction, multiplication and division of signed numbers.

Remarks: The division keeps the whole part of the result.

Example:

```
> 7 3 + .
10
> 7 3 - .
4
> 7 3 * .
21
> 7 3 / .
2
> 30000 30000 + .
-5536
```

### MOD and /MOD

Format:

```forth
MOD ( n1 n2 -- rem )
/MOD ( n1 n2 -- rem quot )
```

Purpose: The remainder of a division, alone or with the quotient.

Example:

```
> 17 5 MOD .
2
> 17 5 /MOD . .
3 2
```

### */ and */MOD

Format:

```forth
*/ ( n1 n2 n3 -- n4 )
*/MOD ( n1 n2 n3 -- rem quot )
```

Purpose: To compute n1 times n2 divided by n3. The product has 32 bits, so it does not overflow.

Remarks: Use these words to scale a number by a fraction.

Example:

```
> 30000 3 4 */ .
22500
> 100 7 3 */MOD . .
233 1
```

### 1+, 1-, 2* and 2/

Format:

```forth
1+ ( n -- n+1 )
1- ( n -- n-1 )
2* ( x1 -- x2 )
2/ ( x1 -- x2 )
```

Purpose: Short forms of common operations. 2* and 2/ shift by one bit.

Remarks: 2/ keeps the sign of the number.

Example:

```
> 5 1+ .
6
> 5 2* .
10
> -8 2/ .
-4
```

### NEGATE, ABS, MAX and MIN

Format:

```forth
NEGATE ( n1 -- n2 )
ABS ( n -- u )
MAX ( n1 n2 -- n3 )
MIN ( n1 n2 -- n3 )
```

Purpose: To change the sign, to take the absolute value, and to take the larger or the smaller of two numbers.

Example:

```
> 5 NEGATE .
-5
> -5 ABS .
5
> 3 -9 MAX .
3
> 3 -9 MIN .
-9
```

### Double numbers

Format:

```forth
S>D ( n -- d )
M+ ( d n -- d )
DABS ( d -- ud )
DNEGATE ( d1 -- d2 )
```

Purpose: A double number has 32 bits and uses two items, the high cell on top. S>D makes a double number from a single one.

Remarks: The kernel cannot read a double number from the keyboard, and it has no word that prints one. Use the output words of the next chapter with <# and #>.

Example:

```
> -3 S>D . .
-1 -3
> 30000 S>D 30000 M+ <# #S #> TYPE
60000
```

### Mixed precision

Format:

```forth
UM* ( u1 u2 -- ud )
M* ( n1 n2 -- d )
UM/MOD ( ud u -- rem quot )
SM/REM ( d n -- rem quot )
FM/MOD ( d n -- rem quot )
```

Purpose: Multiplication with a double result, and division of a double number.

Remarks: SM/REM rounds the quotient toward 0. FM/MOD rounds it down. The result differs when the signs of the two numbers differ.

Example:

```
> 1000 1000 UM* <# #S #> TYPE
1000000
> -7 S>D 2 SM/REM . .
-3 -1
> -7 S>D 2 FM/MOD . .
-4 1
```

## Logic and comparison

A flag is a cell: 0 is false, and -1 (all bits set) is true.

### AND, OR, XOR and INVERT

Format:

```forth
AND ( x1 x2 -- x3 )
OR ( x1 x2 -- x3 )
XOR ( x1 x2 -- x3 )
INVERT ( x1 -- x2 )
```

Purpose: Operations on each bit.

Example:

```
> 12 10 AND .
8
> 12 10 OR .
14
> 12 10 XOR .
6
> 0 INVERT .
-1
```

### LSHIFT, RSHIFT and ><

Format:

```forth
LSHIFT ( x u -- x2 )
RSHIFT ( x u -- x2 )
>< ( x -- x2 )
```

Purpose: To shift a cell left or right by u bits, and to exchange its two bytes.

Remarks: RSHIFT puts zeros in the high bits.

Example:

```
> 1 4 LSHIFT .
16
> -1 12 RSHIFT .
15
> HEX 1234 >< U. DECIMAL
3412
```

### Comparisons

Format:

```forth
= ( x1 x2 -- flag )
<> ( x1 x2 -- flag )
< ( n1 n2 -- flag )
> ( n1 n2 -- flag )
U< ( u1 u2 -- flag )
U> ( u1 u2 -- flag )
```

Purpose: To compare two items. U< and U> compare unsigned numbers.

Example:

```
> 3 3 = .
-1
> -1 1 < .
-1
> -1 1 U< .
0
```

### 0=, 0< and WITHIN

Format:

```forth
0= ( x -- flag )
0< ( n -- flag )
WITHIN ( n low high -- flag )
```

Purpose: To test for zero, for a negative number, and for a range. WITHIN is true if low <= n < high.

Remarks: 0= also reverses a flag.

Example:

```
> 0 0= .
-1
> -5 0< .
-1
> 5 1 10 WITHIN .
-1
> 10 1 10 WITHIN .
0
```

## Memory

An address is a cell. A cell uses two bytes, the high byte first. Be careful: a store to a wrong address can stop the system.

### VARIABLE, ! and @

Format:

```forth
VARIABLE name ( -- )
! ( x a-addr -- )
@ ( a-addr -- x )
```

Purpose: VARIABLE defines a word that gives the address of a new cell. ! stores a value there, and @ reads it.

Example:

```
> VARIABLE SCORE
> 25 SCORE !
> SCORE @ .
25
```

### +!

Format:

```forth
+! ( n a-addr -- )
```

Purpose: To add n to the cell at the address.

Example:

```
> VARIABLE N 10 N !
> 5 N +! N @ .
15
```

### C!, C@, 2! and 2@

Format:

```forth
C! ( char c-addr -- )
C@ ( c-addr -- char )
2! ( x1 x2 a-addr -- )
2@ ( a-addr -- x1 x2 )
```

Purpose: To store and to read one byte, or two cells.

Example:

```
> VARIABLE V HEX 1234 V ! V C@ U. DECIMAL
12
```

### HERE, ALLOT, "," and C,

Format:

```forth
HERE ( -- addr )
ALLOT ( n -- )
, ( x -- )
C, ( char -- )
```

Purpose: HERE gives the next free address of the dictionary. ALLOT reserves n bytes. "," stores a cell there and C, stores a byte.

Remarks: Use them after CREATE to make a table.

Example:

```
> CREATE TABLE 10 , 20 , 30 ,
> TABLE 2 CELLS + @ .
30
```

### CELL, CELLS, CELL+, CHARS and CHAR+

Format:

```forth
CELL ( -- n )
CELLS ( n -- n2 )
CELL+ ( a-addr -- a-addr2 )
CHARS ( n -- n2 )
CHAR+ ( c-addr -- c-addr2 )
```

Purpose: To compute addresses in a table.

Remarks: ALIGN and ALIGNED do nothing on this CPU. They exist for portable programs.

Example:

```
> CELL . 3 CELLS . 3 CHARS .
2 6 3
```

### FILL, MOVE, CMOVE and CMOVE>

Format:

```forth
FILL ( c-addr u char -- )
MOVE ( addr1 addr2 u -- )
CMOVE ( c-addr1 c-addr2 u -- )
CMOVE> ( c-addr1 c-addr2 u -- )
```

Purpose: FILL writes a byte u times. The other words copy u bytes from the first address to the second.

Remarks: MOVE is correct when the two areas overlap. CMOVE copies from the start and CMOVE> from the end.

Example:

```
> CREATE B 8 ALLOT
> B 8 CHAR * FILL B 8 TYPE
********
```

## Control structures

These words work only inside a definition. Outside a definition, most of them give ERR-COMP. The exceptions are I, J, EXIT and UNLOOP. I and J leave a number that has no meaning. EXIT does nothing. UNLOOP damages the system: the simulator stops, and you must start Forth again.

### IF, ELSE and THEN

Format:

```forth
flag IF true-part THEN
flag IF true-part ELSE false-part THEN
```

Purpose: To run a part of a definition only if the flag is not 0.

Remarks: THEN ends the structure. The words after THEN always run.

Example:

```
> : SIGN? ( n -- ) 0< IF ." negative" ELSE ." positive" THEN ;
> -4 SIGN?
negative
> 4 SIGN?
positive
```

### BEGIN, UNTIL and AGAIN

Format:

```forth
BEGIN body flag UNTIL
BEGIN body AGAIN
```

Purpose: UNTIL repeats the body until the flag is true. AGAIN repeats it without end.

Remarks: Leave a loop with AGAIN through EXIT or ABORT.

Example:

```
> : DOWN ( n -- ) BEGIN DUP . 1- DUP 0= UNTIL DROP ;
> 4 DOWN
4 3 2 1
```

### WHILE and REPEAT

Format:

```forth
BEGIN test flag WHILE body REPEAT
```

Purpose: To test before the body. The loop ends when the flag is false.

Example:

```
> : HALVE ( n -- ) BEGIN DUP 0 > WHILE DUP . 2/ REPEAT DROP ;
> 40 HALVE
40 20 10 5 2 1
```

### DO, LOOP, +LOOP and I

Format:

```forth
limit start DO body LOOP
limit start DO body step +LOOP
I ( -- n )
```

Purpose: To count from start to limit. I gives the current value. LOOP adds 1, and +LOOP adds step.

Remarks: The loop with LOOP ends before the value reaches the limit. The body always runs at least once.

Example:

```
> : COUNT5 5 0 DO I . LOOP ;
> COUNT5
0 1 2 3 4
> : EVENS 10 0 DO I . 2 +LOOP ;
> EVENS
0 2 4 6 8
```

### J, LEAVE and UNLOOP

Format:

```forth
J ( -- n )
LEAVE ( -- )
UNLOOP ( -- )
```

Purpose: J gives the value of the outer loop. LEAVE ends the loop at once. UNLOOP removes the loop values, and it must come before an EXIT inside a loop.

Example:

```
> : GRID 3 0 DO 3 0 DO J . I . SPACE LOOP LOOP ;
> GRID
0 0  0 1  0 2  1 0  1 1  1 2  2 0  2 1  2 2
> : FIRST 10 0 DO I 3 = IF LEAVE THEN I . LOOP ;
> FIRST
0 1 2
```

### EXIT and RECURSE

Format:

```forth
EXIT ( -- )
RECURSE ( -- )
```

Purpose: EXIT returns from the definition. RECURSE calls the definition that you are writing.

Example:

```
> : FACT ( n -- n! ) DUP 2 < IF DROP 1 EXIT THEN DUP 1- RECURSE * ;
> 7 FACT .
5040
```

## Defining words

These words add new words to the dictionary.

### : and ;

Format:

```forth
: name body ;
```

Purpose: To define a new word. The body runs when you type the name.

Remarks: A definition can use more than one line. A name can have up to 127 characters, and upper case and lower case differ.

Example:

```
> : SQUARE DUP * ;
> 9 SQUARE .
81
```

### CONSTANT

Format:

```forth
CONSTANT name ( n -- )
```

Purpose: To define a word that gives the value n.

Example:

```
> 26 CONSTANT COLUMNS
> COLUMNS 2 * .
52
```

### CREATE and DOES>

Format:

```forth
CREATE name ( -- )
DOES> ( -- addr )
```

Purpose: CREATE defines a word that gives the address of its data. DOES> gives such words a new action.

Example:

```
> : ARRAY CREATE CELLS ALLOT DOES> SWAP CELLS + ;
> 10 ARRAY A
> 42 3 A ! 3 A @ .
42
```

### IMMEDIATE, [ , ] and LITERAL

Format:

```forth
IMMEDIATE ( -- )
[ ( -- )
] ( -- )
LITERAL ( x -- )
```

Purpose: IMMEDIATE makes the last word run also inside a definition. [ stops the compiler and ] starts it again. LITERAL puts a value into a definition.

Example:

```
> : SECONDS [ 60 60 * ] LITERAL ;
> SECONDS .
3600
```

### ' , ['] and EXECUTE

Format:

```forth
' name ( -- xt )
['] name ( -- xt )
EXECUTE ( xt -- )
```

Purpose: ' gives the execution token of a word. ['] does this inside a definition. EXECUTE runs the word of a token.

Example:

```
> : HI ." hi" ;
> ' HI EXECUTE
hi
> : TWICE DUP EXECUTE EXECUTE ;
> : T ['] HI TWICE ;
> T
hihi
```

### POSTPONE and COMPILE,

Format:

```forth
POSTPONE name
COMPILE, ( xt -- )
```

Purpose: For words that build other words. POSTPONE compiles a word into the current definition, also an immediate word.

Example:

```
> : ENDIF POSTPONE THEN ; IMMEDIATE
> : T IF ." yes" ENDIF ;
> 1 T
yes
```

## Characters, strings and output

### EMIT, CR, SPACE, SPACES and BL

Format:

```forth
EMIT ( char -- )
CR ( -- )
SPACE ( -- )
SPACES ( n -- )
BL ( -- char )
```

Purpose: To write one character, a new line, one space or n spaces. BL is the code of a space.

Example:

```
> 65 EMIT 66 EMIT
AB
> : T ." A" 5 SPACES ." B" CR ." C" ;
> T
A     B
C
```

### ." and S"

Format:

```forth
." text"
S" text" ( -- c-addr u )
```

Purpose: ." writes the text when the definition runs. S" gives the address and the length of the text.

Remarks: Use them only inside a definition.

Example:

```
> : NAME S" LH5801" ;
> NAME TYPE
LH5801
```

### CHAR, [CHAR] and (

Format:

```forth
CHAR x ( -- char )
[CHAR] x ( -- char )
( comment )
```

Purpose: CHAR gives the code of a character. [CHAR] does this inside a definition. ( starts a comment that ends at the next ).

Example:

```
> CHAR A .
65
> : STAR [CHAR] * EMIT ; ( write a star )
> STAR
*
```

### TYPE, COUNT and /STRING

Format:

```forth
TYPE ( c-addr u -- )
COUNT ( c-addr1 -- c-addr2 u )
/STRING ( c-addr u n -- c-addr+n u-n )
```

Purpose: TYPE writes u characters. COUNT changes a counted string (a length byte, then the text) to an address and a length. /STRING removes n characters from the start.

Example:

```
> : T S" FORTH" 2 /STRING TYPE ;
> T
RTH
```

### . and U.

Format:

```forth
. ( n -- )
U. ( u -- )
```

Purpose: To write a signed or an unsigned number, then a space.

Example:

```
> -1 .
-1
> -1 U.
65535
```

### BASE, DECIMAL and HEX

Format:

```forth
BASE ( -- a-addr )
DECIMAL ( -- )
HEX ( -- )
```

Purpose: BASE holds the radix of all numbers that Forth reads and writes. DECIMAL sets it to 10 and HEX to 16.

Example:

```
> 255 HEX . DECIMAL
FF
> 2 BASE ! 1010 DECIMAL .
10
```

### <#, #, #S, HOLD, SIGN and #>

Format:

```forth
<# ( -- )
# ( ud -- ud2 )
#S ( ud -- ud2 )
HOLD ( char -- )
SIGN ( n -- )
#> ( ud -- c-addr u )
```

Purpose: To build the text of a number, from the last digit to the first. <# starts, # adds one digit, #S adds all other digits, HOLD adds a character, SIGN adds a minus sign if n is negative, and #> gives the text.

Example:

```
> : .PRICE ( n -- ) S>D <# # # [CHAR] . HOLD #S #> TYPE ;
> 1234 .PRICE
12.34
```

### The input buffer and the system areas

Format:

```forth
TIB ( -- a-addr )
>IN ( -- a-addr )
SOURCE ( -- c-addr u )
STATE ( -- a-addr )
PAD ( -- a-addr )
```

Purpose: TIB holds the line that you type. >IN holds the position that Forth reads in that line, and SOURCE gives the current text. STATE is not 0 while Forth compiles. PAD is a free area for your program.

Example:

```
> STATE @ .
0
```

### ALIGN, ALIGNED and >BODY

Format:

```forth
ALIGN ( -- )
ALIGNED ( addr -- a-addr )
>BODY ( xt -- a-addr )
```

Purpose: ALIGN and ALIGNED are for portable programs, and they change nothing on this CPU. >BODY gives the address of the data of a word that CREATE made.

Example:

```
> CREATE ONE 1 ,
> ' ONE >BODY @ .
1
```

## Input and the interpreter

### KEY, KEY? and ACCEPT

Format:

```forth
KEY ( -- char )
KEY? ( -- flag )
ACCEPT ( c-addr n -- n2 )
```

Purpose: KEY waits for a key. KEY? is true if a key is ready. ACCEPT reads a line of up to n characters and gives its length.

Remarks: The PC-1500 build has its own versions. See the chapter on the PC-1500 words.

### EVALUATE

Format:

```forth
EVALUATE ( c-addr u -- )
```

Purpose: To interpret a string as if you typed it.

Example:

```
> : T S" 6 7 * ." EVALUATE ;
> T
42
```

### WORD, FIND and >NUMBER

Format:

```forth
WORD ( char -- c-addr )
FIND ( c-addr -- c-addr 0 | xt 1 | xt -1 )
>NUMBER ( ud c-addr u -- ud2 c-addr2 u2 )
```

Purpose: WORD reads the next word of the input up to the character. FIND looks for a counted string in the dictionary. >NUMBER adds the digits of a string to a double number.

Example:

```
> BL WORD DUP FIND . DROP
-1
```

### ABORT, ABORT" and QUIT

Format:

```forth
ABORT ( -- )
ABORT" text" ( flag -- )
QUIT ( -- )
```

Purpose: ABORT empties the stacks and waits for a new line. ABORT" does this only if the flag is not 0, and it writes the text first. QUIT empties the return stack only.

Example:

```
> : CHECK ( n -- n ) DUP 0< ABORT" negative" ;
> 5 CHECK .
5
> -5 CHECK .
negative
```

### WORDS, ENVIRONMENT? and BYE

Format:

```forth
WORDS ( -- )
ENVIRONMENT? ( c-addr u -- false )
BYE ( -- )
```

Purpose: WORDS lists the dictionary, the newest word first. ENVIRONMENT? always answers false. BYE leaves Forth.

## PC-1500 words

The PC-1500 build has these words. The examples of this chapter are not run on the simulator image of the other chapters. The LCD is one line of 26 characters.

### PAGE and AT-XY

Format:

```forth
PAGE ( -- )
AT-XY ( x y -- )
```

Purpose: PAGE clears the line. AT-XY moves to column x, from 0 to 26. The value y is ignored.

Example:

```forth
PAGE 10 0 AT-XY 42 EMIT
```

### MORE

Format:

```forth
MORE ( -- a-addr )
```

Purpose: A variable. If it is not 0, output waits for ENTER before a new line. This is the default.

Example:

```forth
0 MORE !
```

### BREAK and ONBREAK

Format:

```forth
BREAK ( -- )
ONBREAK ( -- a-addr )
```

Purpose: BREAK shows BREAK, empties the stacks and goes back to the keyboard. ONBREAK is a variable with the word that runs when you push ON while output waits.

Remarks: The word in ONBREAK must not return. End it with ABORT or THROW.

### LCD-LINE and LCD-COL

Format:

```forth
LCD-LINE ( -- c-addr u )
LCD-COL ( pattern dot -- )
```

Purpose: LCD-LINE gives the text of the display line. LCD-COL draws one column of 7 dots at the dot position 0 to 155.

Example:

```forth
127 0 LCD-COL
```

### ACCEPT, EXITKEYS, ENDKEY and RESULT

Format:

```forth
ACCEPT ( c-addr n -- n2 )
EXITKEYS ( -- a-addr )
ENDKEY ( -- a-addr )
RESULT ( -- a-addr )
```

Purpose: ACCEPT reads a line with the line editor of BASIC, up to 80 characters. EXITKEYS holds the address of a counted list of key codes that also end the line, or 0. ENDKEY holds the key that ended the last line. RESULT holds the column where a result starts.

### KEY, KEY? and CARET

Format:

```forth
KEY ( -- char )
KEY? ( -- flag )
CARET ( -- a-addr )
```

Purpose: KEY waits for a key and gives its code. KEY? is true while a key is held. If CARET is not 0, KEY shows a cursor while the line holds no output.

Remarks: The key SHIFT gives the code 1, and the next key arrives separately.

### POWER-OFF

Format:

```forth
POWER-OFF ( -- )
```

Purpose: To switch the computer off. Push ON, then any key, to continue.

### SYSCALL

Format:

```forth
SYSCALL ( a x y u addr -- a2 x2 y2 u2 flags )
```

Purpose: To call a routine in machine code at addr, with the registers A, X, Y and U from the stack. The word gives back the registers and the flags.

Remarks: A wrong address stops the computer. Routines that return through an error address cannot be called this way.

Example:

```forth
HEX 0 0 0 0 E42C SYSCALL
```

### BYE

Format:

```forth
BYE ( -- )
```

Purpose: On the PC-1500, BYE goes back to BASIC. CALL &3800 starts Forth again. Your definitions are lost.

Remarks: The extended-RAM build starts with CALL &0. When the BASIC program area is in the memory of Forth, its BYE also gives BASIC an empty program.
