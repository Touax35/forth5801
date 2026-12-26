# Requirements

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)

These requirements were written in December 2026 from the code and the tests, after the code. They describe what `forth5801` does and must continue to do. The project owner has not yet approved them.

The column "Verified by" names the evidence. "none" means that no test in this repository covers the requirement. [test-report.md](test-report.md) has the results.

## Forth system (`cam5801`)

| ID | Requirement | Verified by |
|---|---|---|
| FTH-01 | The kernel must provide the ANS Forth core words. | Hayes core test in `make test` |
| FTH-02 | The kernel must use only instructions of the Sharp LH5801 manual. | The assembler `sdaslh5801` accepts no other instruction |
| FTH-03 | Integer arithmetic must give the results of the Python oracle. | `tests/arith.fth` (seeded random cases) |
| FTH-04 | `IF`, `DO`, `LOOP`, `;` and the other compiling words must give `ERR-COMP` outside a definition. A stack that goes below empty must give `ERR-EMTY`. | `tests/cases/`, `tests/sanity.fth` |
| FTH-05 | The PC-1500 build must read keys and write the LCD through the system ROM. | `tests/pc1500.fth` on a fake ROM, `tests/sail/` on the real ROM |
| FTH-06 | `ACCEPT` in the PC-1500 build must behave as the line editor of BASIC. | `tools/cmp_editor.py`, run by hand |
| FTH-07 | `BYE` must return to BASIC and leave the system RAM as BASIC needs it. | part: `tests/pc1500.fth` on the fake ROM. Checked by hand on the real ROM |
| FTH-08 | With `AUTOLOAD`, `COLD` must interpret the source text at that address line by line. | `tests/autoload.fth` |
| FTH-09 | The system must run on a real PC-1500. | none |

## Shell (`forthsh`)

| ID | Requirement | Verified by |
|---|---|---|
| SH-01 | The RUN line must show the stack and the output on one line of 26 characters, and take the input with the line editor of the PC-1500 ROM. | `forthsh/tests/test_forthsh.py`, `make test-pc1500` |
| SH-02 | The editor must edit blocks of 16 lines of 64 characters. | `forthsh/tests/test_forthsh.py` |
| SH-03 | An error in user code must show on the ERR line and keep the shell running. | `forthsh/tests/test_forthsh.py`, `make test-pc1500` |
| SH-04 | The build for the PC-1500 must stop when a source line gives an error. | none. Checked by hand with a bad line |
| SH-05 | The image must start on the real PC-1500 ROM. | none. Checked by hand in the Sail emulator |
