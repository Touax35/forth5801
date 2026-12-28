# The CamelForth/5801 manual

The command `make manual` builds the manual as `camel58-manual.pdf` in this directory. It needs Python 3 and XeLaTeX. The layout follows the manuals that Microsoft supplied with its CP/M products for the Apple II: an introduction, numbered parts with black title pages, and a reference with one entry for each word. The text is new.

`tools/mkmanual.py` puts the chapters of this directory and the other pages of `doc/` in order. The list of the chapters is at the start of that program.

| Page | Part of the manual |
|---|---|
| [Introduction](introduction.md) | Introduction |
| [Operation](operation.md) | Part 1 |
| [The Forth language](language.md) | Part 3 |
| [Word reference](words.md) | Part 3 |
| [Software utilities](utilities.md) | Part 4 |
| [Messages](messages.md), [ASCII codes](ascii.md) | Appendices |

The examples of the word reference are real output. After a change to the kernel, compare them with this command, and add `--write` to write the new output:

```sh
tools/manexamples.py ../../ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801 camel58.ihx doc/manual/words.md
```
