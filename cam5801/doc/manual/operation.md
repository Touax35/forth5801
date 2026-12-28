# Operating CamelForth/5801

## Start Forth

On the host:

```sh
cd forth5801/cam5801
make
make console
```

On a PC-1500, with the program loaded at 3800H, type `CALL &3800` in BASIC and push ENTER. After you load the program, do not type `NEW0`: it clears the RAM that holds Forth.

## Type a line

Type words with one or more spaces between them, then push Enter. Forth runs the words from left to right.

| | Simulator | PC-1500 |
|---|---|---|
| Longest line | 124 characters | 80 characters |
| Editing | Backspace, by your terminal | The line editor of BASIC |
| After a line | `ok` | The output of the line, or the prompt `>` |

Forth knows the difference between upper case and lower case. All words of the kernel are in upper case, except some internal words.

## Output control

On the PC-1500, output that does not fit on the line waits for ENTER. `0 MORE !` turns this off. Push ON to stop a program that waits.

The simulator has no output control. Use the scroll functions of your terminal.

## Start again

An error empties the stack, and Forth waits for a new line. Your definitions stay.

A program in an endless loop does not stop by itself. On the simulator, push Ctrl-C to end the session. Your definitions are then lost.

## Leave Forth

Type `BYE`. The simulator stops. On the PC-1500, `BYE` goes back to BASIC.

## Keep your programs

The kernel has no words for files or blocks. Keep your source in a text file on the host. To run it, see [Software utilities](utilities.md).
