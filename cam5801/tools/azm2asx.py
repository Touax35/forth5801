#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""One-shot converter: CamelForth/80 high-level source (Z80MR syntax) to
ASxxxx (sdaslh5801) syntax for the LH5801 port.

It handles only the *threaded* part of the source: HEAD/IMMED headers, the
hand-expanded headers ('SOURCE, ', [']), DW/DB lists, labels, and the few
'call X' / 'jp X' / 'jr X' code fields.  Z80 code bodies are NOT translated;
the script stops with an error if it meets an unknown instruction, so CPU
code has to be ported by hand.

Rules:
  * every symbol is upper-cased (Z80MR is case-insensitive, ASxxxx is not);
  * AND / OR / XOR labels become LAND / LOR / LXOR (assembler mnemonics);
  * Z80MR numbers 0FFH / 80h become 0xFF / 0x80;
  * 'call X' -> SJP X,  'jp X' / 'jr X' -> JMP X;
  * headers use the HEAD macro of camel58.asm (link chain, flag byte),
    followed by '.db len' and '.ascii' with a delimiter not used in the name.

Usage: azm2asx.py camel80h.azm > camel58h.asm
"""
import re
import sys

RENAME = {"AND": "LAND", "OR": "LOR", "XOR": "LXOR"}
DELIMS = '"/|^!%&'


def sym(tok):
    t = tok.strip()
    u = t.upper()
    return RENAME.get(u, u)


def num_or_sym(tok):
    t = tok.strip()
    if not t:
        return t
    neg = t.startswith("-")
    body = t[1:] if neg else t
    m = re.fullmatch(r"([0-9][0-9A-Fa-f]*)[hH]", body)
    if m:
        v = "0x" + m.group(1).upper().lstrip("0").rjust(1, "0")
        return ("-" if neg else "") + v
    if re.fullmatch(r"[0-9]+", body):
        return t
    if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", body):
        return ("-" if neg else "") + sym(body)
    raise SystemExit(f"cannot convert operand {t!r}")


def ascii_dir(s):
    for d in DELIMS:
        if d not in s:
            return f"\t.ascii\t{d}{s}{d}"
    raise SystemExit(f"no delimiter for {s!r}")


def split_operands(text):
    """Split a DB operand list on commas outside single quotes."""
    out, cur, q = [], "", False
    for ch in text:
        if ch == "'":
            q = not q
            cur += ch
        elif ch == "," and not q:
            out.append(cur)
            cur = ""
        else:
            cur += ch
    out.append(cur)
    return [o.strip() for o in out]


def split_comment(line):
    q = False
    for i, ch in enumerate(line):
        if ch == "'":
            q = not q
        elif ch == ";" and not q:
            return line[:i], line[i:]
    return line, ""


def db_lines(ops):
    """Emit .db / .ascii lines for a DB operand list."""
    out, nums = [], []
    for o in ops:
        if len(o) >= 2 and o[0] == "'" and o[-1] == "'":
            if nums:
                out.append("\t.db\t" + ",".join(nums))
                nums = []
            out.append(ascii_dir(o[1:-1]))
        else:
            nums.append(num_or_sym(o))
    if nums:
        out.append("\t.db\t" + ",".join(nums))
    return out


def head(kind, args, comment):
    # head LABEL,LEN,NAME,ACTION   -- NAME may contain commas
    first = args.split(",", 2)
    label, length, rest = first[0].strip(), first[1].strip(), first[2]
    name, action = rest.rsplit(",", 1)
    name, action = name.strip(), action.strip()
    if len(name) >= 2 and name[0] == "'" and name[-1] == "'":
        name = name[1:-1]
    if int(length) != len(name):
        raise SystemExit(f"length mismatch in {label}: {length} vs {name!r}")
    flag = "1" if kind == "immed" else "0"
    out = [f"\tHEAD\t{flag}" + (f"\t\t{comment}" if comment else ""),
           f"\t.db\t{length}", ascii_dir(name), f"{sym(label)}:"]
    if action.upper() != "DOCODE":
        out.append(f"\tSJP\t{sym(action)}")
    return out


def convert(lines):
    out = []
    pending_manual = None  # collecting a hand-expanded header
    for raw in lines:
        line = raw.rstrip("\n").rstrip()
        code, comment = split_comment(line)
        stripped = code.strip()
        if not stripped:
            out.append(comment.replace(";", ";", 1) if comment else "")
            continue
        m = re.match(r"\s*(head|immed)\s+(.*)$", code, re.I)
        if m:
            out.extend(head(m.group(1).lower(), m.group(2), comment))
            continue
        # hand-expanded header:  DW link / DB f / link DEFL $
        if re.fullmatch(r"DW\s+link", stripped, re.I):
            pending_manual = []
            continue
        if pending_manual is not None and re.fullmatch(r"DB\s+[01]", stripped, re.I):
            pending_manual.append(stripped.split()[1])
            continue
        if pending_manual is not None and re.fullmatch(r"link\s+DEFL\s+\$", stripped, re.I):
            out.append(f"\tHEAD\t{pending_manual[0]}\t\t; hand-expanded header")
            pending_manual = None
            continue
        # optional label
        label = None
        lm = re.match(r"\s*([A-Za-z_][A-Za-z0-9_]*):\s*(.*)$", code)
        if lm:
            label, code = lm.group(1), lm.group(2)
        stripped = code.strip()
        if label:
            out.append(f"{sym(label)}:" + ("" if stripped else (f"\t\t\t{comment}" if comment else "")))
            if not stripped:
                continue
        im = re.match(r"(DW|DB|call|jp|jr)\s+(.*)$", stripped, re.I)
        if not im:
            raise SystemExit(f"untranslatable line: {raw!r}")
        op, args = im.group(1).lower(), im.group(2)
        if op == "dw":
            body = ["\t.dw\t" + ",".join(num_or_sym(a) for a in args.split(","))]
        elif op == "db":
            body = db_lines(split_operands(args))
        elif op == "call":
            body = [f"\tSJP\t{sym(args)}"]
        else:
            body = [f"\tJMP\t{sym(args)}"]
        if comment:
            body[0] += f"\t{comment}"
        out.extend(body)
    return out


def main():
    src = open(sys.argv[1]).readlines()
    print(f"; Generated from {sys.argv[1]} by tools/azm2asx.py, then edited by hand.")
    for line in convert(src):
        print(line)


if __name__ == "__main__":
    main()
