#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""history.py [diff|show|last N] -- read tests/history.csv written by runtests.sh.

  diff   compare the last run with the run before it: tests that
         changed result, and instruction count or size changes
  show   print the rows of the last run
"""
import csv, sys, os

PATH = os.path.join(os.path.dirname(__file__), "..", "tests", "history.csv")
rows = list(csv.DictReader(open(PATH)))
if not rows:
    sys.exit("history is empty")

def runs(rows):
    out = []
    for r in rows:
        if not out or out[-1][0] != r["run"]:
            out.append((r["run"], []))
        out[-1][1].append(r)
    return out

R = runs(rows)
cmd = sys.argv[1] if len(sys.argv) > 1 else "diff"
if cmd == "show":
    for r in R[-1][1]:
        print(",".join(r.values()))
elif cmd == "diff":
    if len(R) < 2:
        sys.exit("need two runs")
    prev = {r["name"]: r for r in R[-2][1]}
    print("run %s (build %s) against run %s (build %s)" % (
        R[-1][0], R[-1][1][0]["build"], R[-2][0], R[-2][1][0]["build"]))
    for r in R[-1][1]:
        p = prev.get(r["name"])
        if p is None:
            print("NEW      %-14s %s" % (r["name"], r["result"]))
        elif p["result"] != r["result"]:
            print("%-8s %-14s was %s" % ("REGRESS" if r["result"] == "FAIL" else "FIXED",
                                         r["name"], p["result"]))
        elif p["inst"] != r["inst"] and r["inst"] != "0":
            d = int(r["inst"]) - int(p["inst"])
            print("SLOWER   %-14s %+d instructions" % (r["name"], d) if d > 0 else
                  "FASTER   %-14s %+d instructions" % (r["name"], d))
    if R[-1][1][0]["bytes"] != R[-2][1][0]["bytes"]:
        print("SIZE     %s -> %s bytes" % (R[-2][1][0]["bytes"], R[-1][1][0]["bytes"]))
