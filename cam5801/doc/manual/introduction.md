# Introduction

## CamelForth/5801 explained

Forth is a programming language and its operating environment in one program. You type words, and Forth runs them at once. You make new words from old words, and each new word becomes a part of the language.

CamelForth/5801 is a Forth for the Sharp LH5801, the CPU of the Sharp PC-1500 pocket computer. It is a port of CamelForth/80 version 1.2, which Bradford J. Rodriguez wrote for the Z80 under CP/M. It follows the ANS Forth standard for its core words.

There are three builds:

| Build | Runs on | Terminal |
|---|---|---|
| Simulator | `ucsim_lh5801` on your computer | Your terminal |
| PC-1500 | A PC-1500 with a CE-155 memory module, or an emulator | The keyboard and the line of 26 characters |
| Extended RAM | A PC-1500 with RAM from 0000H: the Tang Nano 20K board of `nano1500`, or the Sail emulator with `--xram` | As the PC-1500 build |

The PC-1500 build runs on the real PC-1500 ROM in the Sail emulator. The extended-RAM build also runs on the Tang Nano 20K board. No build has run on a real PC-1500 yet.

## System requirements

To build Forth you need `sdaslh5801` and `sdld` of `sdcc-pc1500`, Python 3 and `make`. To run the simulator build you need `ucsim_lh5801` of `ucsim5801`. On a PC-1500 you need a CE-155 module of 8 KB.

## Terms

| Term | Meaning |
|---|---|
| Word | A name that Forth can run |
| Dictionary | The list of all words |
| Stack | The place where words take their values from and leave their results |
| Cell | A value of 16 bits |
| Definition | A new word, between `:` and `;` |
| Kernel | The program that holds the first words |
| Host | Your computer |

## How to use this manual

| Part | Read it to |
|---|---|
| 1. Installation and operation | Build Forth, start it, and type your first words |
| 2. Software and hardware details | Know the memory, the registers and the inside of the system |
| 3. Forth reference manual | Find the format and the purpose of each word |
| 4. Software utilities | Use the programs of the host |

If Forth is new to you, read the tutorial of part 1, then the first chapter of part 3.

## Origin and license

CamelForth is Copyright 1994, 1995 Bradford J. Rodriguez. It is distributed under the GNU General Public License, version 3 or later. This port has the same license.
