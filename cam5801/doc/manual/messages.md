# Error messages

| Message | Cause | What to do |
|---|---|---|
| `NAME?` | Forth does not know the word `NAME`, and it is not a number | Make sure of the spelling and the case. With `HEX`, make sure that all digits are correct |
| `ERR-COMP` | A word that works only inside a definition is used outside one | Put the word in a definition |
| `ERR-EMTY` | A word took more items than the stack held | Look at the stack with `.S` |
| `BREAK` | You pushed ON while output waited (PC-1500) | None. The stack is empty |
| Your own text | `ABORT"` ran | See your program |

After an error, both stacks are empty.

Forth does not report these problems:

- A division by zero. The result has no meaning.
- A result that is too large for a cell.
- A stack that is full. The data stack then writes over the user area.
- A second definition with the same name. The new word hides the old one.
