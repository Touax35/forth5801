# General information about the Forth language

## The line and the words

Forth reads a line one word at a time. A word ends at a space. For each word, Forth looks in the dictionary. If it finds the word, it runs it. If not, it tries to read a number. If that fails too, it gives an error.

## The stack

Words take their values from the data stack and leave their results on it. A number that you type goes on the stack. So you write the values first and the operation last:

```
2 3 + 4 * .
```

This line adds 2 and 3, multiplies the result by 4, and writes 20.

The data stack holds 64 cells. A second stack, the return stack, holds the return addresses and the values of loops.

## Numbers

A number is a cell of 16 bits. The word `BASE` gives the radix, which is 10 at the start. A minus sign before the digits makes the number negative. The kernel reads only single cells.

## Names

A name can have up to 127 characters. It can hold any character except a space.

## Comments

`( text )` is a comment. There must be a space after `(`.

## Compile and run

At the prompt, Forth runs each word. After `:`, it compiles the words into a new definition, up to `;`. Some words are immediate: they run while Forth compiles. The control words, such as `IF` and `DO`, work only inside a definition.

## Words that are not in the kernel

The kernel does not have `\`, `.(`, `TRUE`, `FALSE`, `0>`, numbers of two cells at the keyboard, files or blocks. The file `tests/prelude.fth` defines `\`, `TRUE`, `FALSE` and `.(` in Forth.

`S"`, `."`, `[CHAR]`, `[']` and `ABORT"` work only inside a definition.
