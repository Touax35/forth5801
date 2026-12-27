# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Model of CamelForth/Z80 v1.2 for running forthsh on a PC.

Only what forthsh relies on is modelled, with the kernel's semantics:
16-bit cells, the CamelForth header layout (link, immediate byte, counted
name, code field), WORD at HERE, FIND over LATEST, ?NUMBER, a memory data
stack whose SP@ points at the top item, and a memory return stack for
RP@ / RP!. EMIT drives a 26x1 character display; KEY and KEY? read a
scripted key queue.

Dictionary RAM starts filled with garbage so that variables used without
initialisation show up as they would on real hardware.
"""

from collections import deque
from pathlib import Path

DICT = 0x0400
S0 = 0xEF00             # data stack grows down from here
R0 = 0xFE00             # return stack grows down from here
TIB = 0xF000
PAD = 0xF280            # hold area grows down from PAD
VARS = 0xF400           # BASE STATE >IN 'SOURCE(2) LATEST DP HP

BASE, STATE, TOIN, TICKSOURCE, LATEST, DP, HP = (
    VARS, VARS + 2, VARS + 4, VARS + 6, VARS + 10, VARS + 12, VARS + 14)

DOCOLON, DOVAR, DOCON = 0xF000, 0xF001, 0xF002


class Abort(Exception):
    """Kernel ABORT: back to QUIT."""


class Break(Exception):
    """ON while output waits: run the word in ONBREAK."""


class Stop(Exception):
    """The key script is exhausted."""


def s16(x):
    x &= 0xFFFF
    return x - 0x10000 if x & 0x8000 else x


class Forth:
    def __init__(self, width=26, garbage=0x5A):
        self.m = bytearray([garbage]) * 0x10000
        self.width = width
        self.lcd = [" "] * width
        self.col = 0
        self.newline = False
        self.keys = deque()
        self.feeder = None      # optional callable supplying keys instead
        self.frames = []        # display contents each time a key is read
        self.prims = []
        self.last_line = ""
        self.xt = {}
        self.leaves = []
        self.sp, self.rp, self.ip = S0, R0, 0
        self.set(BASE, 10)
        self.set(STATE, 0)
        self.set(LATEST, 0)
        self.set(DP, DICT)
        self.set(HP, PAD)
        self._define_kernel()

    # memory and stacks -------------------------------------------------
    def get(self, a):
        return self.m[a & 0xFFFF] | self.m[(a + 1) & 0xFFFF] << 8

    def set(self, a, x):
        x &= 0xFFFF
        self.m[a & 0xFFFF] = x & 0xFF
        self.m[(a + 1) & 0xFFFF] = x >> 8

    def push(self, x):
        self.sp -= 2
        self.set(self.sp, x)

    def pop(self):
        x = self.get(self.sp)
        self.sp += 2
        return x

    def spop(self):
        return s16(self.pop())

    def rpush(self, x):
        self.rp -= 2
        self.set(self.rp, x)

    def rpop(self):
        x = self.get(self.rp)
        self.rp += 2
        return x

    @property
    def here(self):
        return self.get(DP)

    def comma(self, x):
        self.set(self.here, x)
        self.set(DP, self.here + 2)

    def ccomma(self, c):
        self.m[self.here] = c & 0xFF
        self.set(DP, self.here + 1)

    def string(self, a, n):
        return bytes(self.m[a:a + n]).decode("latin-1")

    # dictionary ----------------------------------------------------------
    def header(self, name, code, immediate=False):
        self.comma(self.get(LATEST))
        self.ccomma(1 if immediate else 0)
        nfa = self.here
        self.ccomma(len(name))
        for ch in name.encode("latin-1"):
            self.ccomma(ch)
        self.set(LATEST, nfa)
        xt = self.here
        self.comma(code)
        return xt

    def prim(self, name, fn, immediate=False):
        self.prims.append(fn)
        self.xt[name] = self.header(name, len(self.prims) - 1, immediate)

    def find(self, caddr):
        n = self.m[caddr]
        target = bytes(self.m[caddr:caddr + n + 1])
        nfa = self.get(LATEST)
        while nfa:
            if bytes(self.m[nfa:nfa + n + 1]) == target:
                xt = nfa + 1 + (self.m[nfa] & 0x7F)
                return xt, (1 if self.m[nfa - 1] else -1)
            nfa = self.get(nfa - 3)
        return caddr, 0

    # inner interpreter ---------------------------------------------------
    def do_xt(self, xt):
        code = self.get(xt)
        if code < DOCOLON:
            self.prims[code]()
        elif code == DOCOLON:
            self.rpush(self.ip)
            self.ip = xt + 2
        elif code == DOVAR:
            self.push(xt + 2)
        elif code == DOCON:
            self.push(self.get(xt + 2))
        else:
            raise Abort(f"bad code field at {xt:04X}")

    def step(self, xt):
        try:
            self.do_xt(xt)
        except Break:
            self.do_xt(self.get(self.onbreak))

    def run(self, xt):
        saved, self.ip = self.ip, 0
        self.step(xt)
        while self.ip:
            x = self.get(self.ip)
            self.ip += 2
            self.step(x)
        self.ip = saved

    # parsing ---------------------------------------------------------------
    def source(self):
        return self.get(TICKSOURCE + 2), self.get(TICKSOURCE)

    def word(self, delim):
        addr, length = self.source()
        i = self.get(TOIN)
        while i < length and self.m[addr + i] == delim:
            i += 1
        start = i
        while i < length and self.m[addr + i] != delim:
            i += 1
        text = bytes(self.m[addr + start:addr + i])
        self.set(TOIN, i + 1 if i < length else i)
        h = self.here
        self.m[h] = len(text)
        self.m[h + 1:h + 1 + len(text)] = text
        self.m[h + 1 + len(text)] = 32
        return h

    def parse_name(self):
        a = self.word(32)
        return self.string(a + 1, self.m[a])

    def number(self, caddr):
        text = self.string(caddr + 1, self.m[caddr])
        neg = False
        if text[:1] in "+-" and text:
            neg = text[0] == "-"
            text = text[1:]
        base, value = self.get(BASE), 0
        for ch in text:
            if "0" <= ch <= "9":
                d = ord(ch) - 48
            elif "A" <= ch <= "Z":
                d = ord(ch) - 55
            else:
                return None
            if d >= base:
                return None
            value = value * base + d
        return -value if neg else value

    def interpret(self):
        while True:
            a = self.word(32)
            if self.m[a] == 0:
                return
            xt, flag = self.find(a)
            if flag:
                if flag == 1 or self.get(STATE) == 0:
                    self.run(xt)
                else:
                    self.comma(xt)
            else:
                n = self.number(a)
                if n is None:
                    raise Abort(self.string(a + 1, self.m[a]) + " ?")
                if self.get(STATE):
                    self.comma(self.xt["lit"])
                    self.comma(n)
                else:
                    self.push(n)

    def evaluate_text(self, text):
        data = text.encode("latin-1")
        self.m[TIB:TIB + len(data)] = data
        self.set(TICKSOURCE, len(data))
        self.set(TICKSOURCE + 2, TIB)
        self.set(TOIN, 0)
        self.interpret()

    def quit_reset(self):
        self.sp, self.rp, self.ip = S0, R0, 0
        self.set(STATE, 0)

    def load_file(self, path):
        for lineno, line in enumerate(Path(path).read_text().splitlines(), 1):
            try:
                self.evaluate_text(line)
            except Abort as e:
                self.quit_reset()
                raise Abort(f"{path}:{lineno}: {e}") from None

    # display and keyboard --------------------------------------------------
    # The output rules of cam5801 on the PC-1500: a new line or a full line
    # waits for ENTER (unless MORE is 0) and clears the display.
    def hold(self):
        if self.get(self.more):
            while (k := self.key()) != self.ENTER:
                if k == self.ON:
                    self.page()
                    raise Break
        self.page()

    def page(self):
        self.lcd, self.col, self.newline = [" "] * self.width, 0, False

    def emit(self, c):
        if c in (10, 13):
            self.newline = True
            return
        if self.newline:
            self.newline = False
            if self.col:
                self.hold()
        if self.col == self.width:
            if c == 32:
                return
            self.hold()
        self.lcd[self.col] = chr(c)
        self.col += 1

    def at_xy(self, x):
        self.col, self.newline = min(x, self.width), False

    def lcd_line(self):
        """( -- c-addr u ) The text up to the cursor, from a kernel buffer."""
        for i, ch in enumerate(self.lcd):
            self.m[self.outbuf + i] = ord(ch)
        self.push(self.outbuf)
        self.push(self.col)

    @property
    def display(self):
        return "".join(self.lcd)

    def key(self):
        self.frames.append(self.display)
        if self.feeder:
            return self.feeder()
        if not self.keys:
            raise Stop
        return self.keys.popleft()

    # The line editor of cam5801's ACCEPT, which is that of the PC-1500 ROM
    # (cam5801/doc/pc1500-editor.md), with the key codes of constants.fs.
    # The cursor blinks on a character on the PC-1500. Here it is a block.
    LEFT, RIGHT, DEL, INS, CL, ENTER, ON = (
        130, 131, 136, 137, 27, 13, 14)

    def show_edit(self, line, cur):
        cells = line + "_" if cur == len(line) else (
            line[:cur] + "\x7f" + line[cur + 1:])
        start = max(0, cur - (self.width - 1))
        self.lcd = list(cells[start:start + self.width].ljust(self.width))

    def accept(self, limit):
        """The line typed; self.last_line keeps it for LEFT and RIGHT."""
        exits = self.get(self.exitkeys)
        exits = self.m[exits + 1:exits + 1 + self.m[exits]] if exits else b""
        shown = self.display[self.get(self.result):].strip()
        line, cur, typed = self.last_line, 0, False
        while True:
            k = self.key()
            if k == self.ENTER or k in exits and (k < 32 or k > 126 or not typed):
                break
            if 32 <= k < 127:
                if not typed:
                    line = shown if k == 32 else ""
                    cur = len(line)
                if cur < 80:
                    line = line[:cur] + chr(k) + line[cur + 1:]
                    cur += 1
            elif k == self.CL:
                line, cur = "", 0
            elif k in (self.LEFT, self.RIGHT) and not typed:
                cur = len(line) if k == self.LEFT else 0
            elif k == self.LEFT:
                cur = max(0, cur - 1)
            elif k == self.RIGHT:
                cur = min(len(line), cur + 1)
            elif k == self.DEL and typed:
                line = line[:cur] + line[cur + 1:]
            elif k == self.INS and typed and len(line) < 80:
                line = line[:cur] + " " + line[cur:]
            else:
                continue            # the kernel drops the other keys
            typed = True
            self.show_edit(line, cur)
        if typed:
            self.last_line = line
        self.set(self.endkey, k)
        self.page()
        return line[:limit] if typed else ""

    def key_q(self):
        if self.feeder:
            return self.feeder(peek=True)
        if not self.keys:
            self.frames.append(self.display)
            raise Stop
        return True

    # kernel ------------------------------------------------------------------
    def _define_kernel(self):
        P = self.prim
        push, pop, spop = self.push, self.pop, self.spop

        def binop(f):
            return lambda: push(f(spop(), spop()))

        def flag(b):
            return 0xFFFF if b else 0

        # runtime words
        def lit():
            push(self.get(self.ip))
            self.ip += 2

        def branch():
            self.ip = self.get(self.ip)

        def qbranch():
            if pop() == 0:
                self.ip = self.get(self.ip)
            else:
                self.ip += 2

        def xdo():
            start, limit = pop(), pop()
            self.rpush(limit)
            self.rpush(start)

        def xloop(n=None):
            if n is None:
                n = 1
            idx, lim = self.get(self.rp), self.get(self.rp + 2)
            od = s16(idx - lim)
            nd = od + n
            if (n >= 0 and od < 0 <= nd) or (n < 0 and nd < 0 <= od):
                self.rp += 4
                self.ip += 2
            else:
                self.set(self.rp, idx + n)
                self.ip = self.get(self.ip)

        def xsquote():
            n = self.m[self.ip]
            push(self.ip + 1)
            push(n)
            self.ip += 1 + n

        def exit_():
            self.ip = self.rpop()

        P("lit", lit)
        P("branch", branch)
        P("?branch", qbranch)
        P("(do)", xdo)
        P("(loop)", lambda: xloop(1))
        P("(+loop)", lambda: xloop(spop()))
        P("(S\")", xsquote)
        P("EXIT", exit_)
        P("EXECUTE", lambda: self.do_xt(pop()))
        P("I", lambda: push(self.get(self.rp)))
        P("J", lambda: push(self.get(self.rp + 4)))

        def unloop():
            self.rp += 4
        P("UNLOOP", unloop)

        # stack
        def dup():
            push(self.get(self.sp))

        def drop():
            self.sp += 2

        def swap():
            a, b = pop(), pop()
            push(a)
            push(b)

        def over():
            push(self.get(self.sp + 2))

        def rot():
            c, b, a = pop(), pop(), pop()
            push(b)
            push(c)
            push(a)

        def qdup():
            if self.get(self.sp):
                dup()

        def spstore():
            self.sp = pop()

        def spfetch():
            push(self.sp)

        def rpstore():
            self.rp = pop()

        P("DUP", dup)
        P("DROP", drop)
        P("SWAP", swap)
        P("OVER", over)
        P("ROT", rot)
        P("?DUP", qdup)
        P("NIP", lambda: (swap(), drop()))
        P("TUCK", lambda: (swap(), over()))
        P("2DUP", lambda: (over(), over()))
        P("2DROP", lambda: (drop(), drop()))
        P(">R", lambda: self.rpush(pop()))
        P("R>", lambda: push(self.rpop()))
        P("R@", lambda: push(self.get(self.rp)))
        P("SP@", spfetch)
        P("SP!", spstore)
        P("RP@", lambda: push(self.rp))
        P("RP!", rpstore)
        P("DEPTH", lambda: push((S0 - self.sp) // 2))

        # memory
        def store():
            a, x = pop(), pop()
            self.set(a, x)

        def cstore():
            a, c = pop(), pop()
            self.m[a] = c & 0xFF

        def plusstore():
            a, x = pop(), pop()
            self.set(a, self.get(a) + x)

        def twostore():
            a, x2, x1 = pop(), pop(), pop()
            self.set(a, x2)
            self.set(a + 2, x1)

        def twofetch():
            a = pop()
            push(self.get(a + 2))
            push(self.get(a))

        def fill():
            c, n, a = pop(), pop(), pop()
            self.m[a:a + n] = bytes([c & 0xFF]) * n

        def cmove():
            n, d, s = pop(), pop(), pop()
            for i in range(n):
                self.m[d + i] = self.m[s + i]

        def cmoveup():
            n, d, s = pop(), pop(), pop()
            for i in reversed(range(n)):
                self.m[d + i] = self.m[s + i]

        P("@", lambda: push(self.get(pop())))
        P("!", store)
        P("C@", lambda: push(self.m[pop()]))
        P("C!", cstore)
        P("+!", plusstore)
        P("2!", twostore)
        P("2@", twofetch)
        P("FILL", fill)
        P("CMOVE", cmove)
        P("CMOVE>", cmoveup)

        # arithmetic and logic
        P("+", binop(lambda b, a: a + b))
        P("-", binop(lambda b, a: a - b))
        P("*", binop(lambda b, a: a * b))
        P("AND", binop(lambda b, a: a & b))
        P("OR", binop(lambda b, a: a | b))
        P("XOR", binop(lambda b, a: a ^ b))
        P("MIN", binop(lambda b, a: min(a, b)))
        P("MAX", binop(lambda b, a: max(a, b)))
        P("=", binop(lambda b, a: flag(a == b)))
        P("<>", binop(lambda b, a: flag(a != b)))
        P("<", binop(lambda b, a: flag(a < b)))
        P(">", binop(lambda b, a: flag(a > b)))
        P("U<", lambda: push(flag(pop() > pop())))
        P("U>", lambda: push(flag(pop() < pop())))
        P("UMIN", lambda: push(min(pop(), pop())))
        P("1+", lambda: push(pop() + 1))
        P("1-", lambda: push(pop() - 1))
        P("2*", lambda: push(pop() << 1))
        P("CELLS", lambda: push(pop() << 1))
        P("NEGATE", lambda: push(-spop()))
        P("INVERT", lambda: push(~pop()))
        P("ABS", lambda: push(abs(spop())))
        P("0=", lambda: push(flag(pop() == 0)))
        P("0<", lambda: push(flag(spop() < 0)))

        def within():
            hi, lo, n = pop(), pop(), pop()
            push(flag(((n - lo) & 0xFFFF) < ((hi - lo) & 0xFFFF)))
        P("WITHIN", within)

        # strings
        def count():
            a = pop()
            push(a + 1)
            push(self.m[a])

        def slashstring():
            n, u, a = spop(), pop(), pop()
            push(a + n)
            push(u - n)

        def tocounted():
            dst, n, src = pop(), pop(), pop()
            self.m[dst] = n & 0xFF
            self.m[dst + 1:dst + 1 + n] = self.m[src:src + n]

        def sequal():
            n, a2, a1 = pop(), pop(), pop()
            s1, s2 = bytes(self.m[a1:a1 + n]), bytes(self.m[a2:a2 + n])
            push(0 if s1 == s2 else (-1 if s1 < s2 else 1))

        def skip():
            c, u, a = pop(), pop(), pop()
            while u and self.m[a] == c:
                a, u = a + 1, u - 1
            push(a)
            push(u)

        def scan():
            c, u, a = pop(), pop(), pop()
            while u and self.m[a] != c:
                a, u = a + 1, u - 1
            push(a)
            push(u)

        P("COUNT", count)
        P("/STRING", slashstring)
        P(">COUNTED", tocounted)
        P("S=", sequal)
        P("SKIP", skip)
        P("SCAN", scan)

        # numeric output
        def hold(c):
            self.set(HP, self.get(HP) - 1)
            self.m[self.get(HP)] = c

        def num():
            hi, lo = pop(), pop()
            ud = hi << 16 | lo
            d = ud % self.get(BASE)
            ud //= self.get(BASE)
            hold(d + 48 if d < 10 else d + 55)
            push(ud & 0xFFFF)
            push(ud >> 16)

        def nums():
            num()
            while self.get(self.sp) or self.get(self.sp + 2):
                num()

        def numgreater():
            drop()
            drop()
            push(self.get(HP))
            push(PAD - self.get(HP))

        def sign():
            if spop() < 0:
                hold(45)

        P("<#", lambda: self.set(HP, PAD))
        P("#", num)
        P("#S", nums)
        P("#>", numgreater)
        P("SIGN", sign)
        P("HOLD", lambda: hold(pop()))

        # variables and constants
        for name, addr in (("BASE", BASE), ("STATE", STATE), (">IN", TOIN),
                           ("'SOURCE", TICKSOURCE), ("LATEST", LATEST),
                           ("DP", DP), ("HP", HP), ("PAD", PAD),
                           ("TIB", TIB), ("S0", S0), ("BL", 32)):
            P(name, (lambda v: lambda: push(v))(addr))
        P("SOURCE", lambda: (push(self.source()[0]), push(self.source()[1])))
        P("DECIMAL", lambda: self.set(BASE, 10))
        P("HEX", lambda: self.set(BASE, 16))
        P("HERE", lambda: push(self.here))
        P("ALLOT", lambda: self.set(DP, self.here + pop()))
        P(",", lambda: self.comma(pop()))
        P("C,", lambda: self.ccomma(pop()))
        P("COMPILE,", lambda: self.comma(pop()))
        P("NFA>LFA", lambda: push(pop() - 3))

        # I/O
        def type_():
            n, a = pop(), pop()
            for i in range(n):
                self.emit(self.m[a + i])

        def dot():
            n = spop()
            for ch in f"{'-' if n < 0 else ''}{self._fmt(abs(n))} ":
                self.emit(ord(ch))

        def udot():
            for ch in f"{self._fmt(pop())} ":
                self.emit(ord(ch))

        P("EMIT", lambda: self.emit(pop()))
        P("KEY", lambda: push(self.key()))
        def accept():
            n, a = pop(), pop()
            line = self.accept(n).encode("latin-1")
            self.m[a:a + len(line)] = line
            push(len(line))

        for name in ("EXITKEYS", "ENDKEY", "RESULT"):
            setattr(self, name.lower(), self.header(name, DOVAR) + 2)
            self.comma(0)
        P("ACCEPT", accept)
        def brk():
            raise Abort("BREAK")

        P("BREAK", brk)
        self.onbreak = self.header("ONBREAK", DOVAR) + 2
        self.comma(self.xt["BREAK"])
        self.more = self.header("MORE", DOVAR) + 2
        self.comma(0xFFFF)
        self.outbuf = self.here
        self.set(DP, self.here + self.width)
        P("LCD-LINE", self.lcd_line)
        P("PAGE", self.page)
        P("AT-XY", lambda: (pop(), self.at_xy(pop())))
        P("KEY?", lambda: push(flag(self.key_q())))
        P("TYPE", type_)
        P("CR", lambda: self.emit(13))
        P("SPACE", lambda: self.emit(32))
        P("SPACES", lambda: [self.emit(32) for _ in range(max(0, spop()))])
        P(".", dot)
        P("U.", udot)

        # parsing and compiling
        def abort():
            raise Abort("ABORT")

        def qabort():
            n, a, f = pop(), pop(), pop()
            if f:
                raise Abort(self.string(a, n))

        def word():
            push(self.word(pop()))

        def find():
            xt, f = self.find(pop())
            push(xt)
            push(f)

        def qnumber():
            a = pop()
            n = self.number(a)
            if n is None:
                push(a)
                push(0)
            else:
                push(n)
                push(0xFFFF)

        def evaluate():
            n, a = pop(), pop()
            saved = (self.get(TICKSOURCE), self.get(TICKSOURCE + 2),
                     self.get(TOIN))
            self.set(TICKSOURCE, n)
            self.set(TICKSOURCE + 2, a)
            self.set(TOIN, 0)
            self.interpret()
            self.set(TICKSOURCE, saved[0])
            self.set(TICKSOURCE + 2, saved[1])
            self.set(TOIN, saved[2])

        P("ABORT", abort)
        P("?ABORT", qabort)
        P("WORD", word)
        P("FIND", find)
        P("?NUMBER", qnumber)
        P("EVALUATE", evaluate)
        P("CHAR", lambda: push(self.m[self.word(32) + 1]))

        def colon():
            self.header(self.parse_name(), DOCOLON)
            latest = self.get(LATEST)
            self.m[latest] |= 0x80
            self.set(STATE, 0xFFFF)

        def semicolon():
            self.comma(self.xt["EXIT"])
            latest = self.get(LATEST)
            self.m[latest] &= 0x7F
            self.set(STATE, 0)

        def create():
            self.header(self.parse_name(), DOVAR)

        def variable():
            create()
            self.set(DP, self.here + 2)

        def constant():
            self.header(self.parse_name(), DOCON)
            self.comma(pop())

        def immediate():
            self.m[self.get(LATEST) - 1] = 1

        def tick():
            a = self.word(32)
            xt, f = self.find(a)
            if not f:
                raise Abort(self.string(a + 1, self.m[a]) + " ?")
            return xt

        def postpone():
            xt, f = self.find(self.word(32))
            if not f:
                raise Abort("POSTPONE ?")
            if f == 1:
                self.comma(xt)
            else:
                self.comma(self.xt["lit"])
                self.comma(xt)
                self.comma(self.xt["COMPILE,"])

        def literal():
            if self.get(STATE):
                self.comma(self.xt["lit"])
                self.comma(pop())

        def compile_string():
            self.comma(self.xt["(S\")"])
            a = self.word(34)
            self.set(DP, self.here + self.m[a] + 1)

        def dotquote():
            compile_string()
            self.comma(self.xt["TYPE"])

        def abortquote():
            compile_string()
            self.comma(self.xt["?ABORT"])

        def bracket_char():
            self.comma(self.xt["lit"])
            self.comma(self.m[self.word(32) + 1])

        def bracket_tick():
            self.comma(self.xt["lit"])
            self.comma(tick())

        P(":", colon)
        P(";", semicolon, True)
        P("CREATE", create)
        P("VARIABLE", variable)
        P("CONSTANT", constant)
        P("IMMEDIATE", immediate)
        P("'", lambda: push(tick()))
        P("[']", bracket_tick, True)
        P("POSTPONE", postpone, True)
        P("LITERAL", literal, True)
        P("S\"", compile_string, True)
        P(".\"", dotquote, True)
        P("ABORT\"", abortquote, True)
        P("[CHAR]", bracket_char, True)
        P("(", lambda: self.word(41), True)
        P("[", lambda: self.set(STATE, 0), True)
        P("]", lambda: self.set(STATE, 0xFFFF))
        P("RECURSE", lambda: self.comma(
            self.get(LATEST) + 1 + (self.m[self.get(LATEST)] & 0x7F)), True)

        # control structures, compiled with the data stack as in CamelForth
        def c_if():
            self.comma(self.xt["?branch"])
            push(self.here)
            self.comma(0)

        def c_then():
            self.set(pop(), self.here)

        def c_else():
            self.comma(self.xt["branch"])
            new = self.here
            self.comma(0)
            c_then()
            push(new)

        def c_until():
            self.comma(self.xt["?branch"])
            self.comma(pop())

        def c_again():
            self.comma(self.xt["branch"])
            self.comma(pop())

        def c_repeat():
            swap()
            c_again()
            c_then()

        def c_do():
            self.comma(self.xt["(do)"])
            push(self.here)
            self.leaves.append([])

        def c_endloop(name):
            self.comma(self.xt[name])
            self.comma(pop())
            for a in self.leaves.pop():
                self.set(a, self.here)

        def c_leave():
            self.comma(self.xt["UNLOOP"])
            self.comma(self.xt["branch"])
            self.leaves[-1].append(self.here)
            self.comma(0)

        P("IF", c_if, True)
        P("THEN", c_then, True)
        P("ELSE", c_else, True)
        P("BEGIN", lambda: push(self.here), True)
        P("UNTIL", c_until, True)
        P("AGAIN", c_again, True)
        P("WHILE", c_if, True)
        P("REPEAT", c_repeat, True)
        P("DO", c_do, True)
        P("LOOP", lambda: c_endloop("(loop)"), True)
        P("+LOOP", lambda: c_endloop("(+loop)"), True)
        P("LEAVE", c_leave, True)

    def _fmt(self, u):
        base, digits = self.get(BASE), ""
        while True:
            d = u % base
            digits = chr(d + 48 if d < 10 else d + 55) + digits
            u //= base
            if not u:
                return digits


SOURCES = ["constants.fs", "catch.fs", "blocks.fs", "line26.fs",
           "vp-core.fs", "vp-show.fs", "vp-edit.fs", "vp-nav.fs",
           "vp-keys.fs", "shell.fs", "capture.fs"]


def load_forthsh(src_dir=None, **kw):
    src_dir = Path(src_dir or Path(__file__).resolve().parent.parent / "src")
    f = Forth(**kw)
    for name in SOURCES:
        f.load_file(src_dir / name)
    return f
