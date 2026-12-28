#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Build the CamelForth/5801 manual (PDF) from the Markdown pages of doc/.

Usage: mkmanual.py OUTPUT.pdf

It handles the Markdown that doc/ uses: headings, paragraphs, lists,
tables, fenced code, inline code, bold, italics and links. It needs
XeLaTeX.
"""
import os
import re
import shutil
import subprocess
import sys

DOCS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "doc")

# (part title, pages). A part without a title is front or back matter.
BOOK = [
    (None, ["manual/introduction.md"]),
    ("Installation and operation", ["tutorial.md", "manual/operation.md"]),
    ("Software and hardware details", [
        "reference.md", "pc1500-editor.md", "howto.md", "explanation.md"]),
    ("Forth reference manual", ["manual/language.md", "manual/words.md"]),
    ("Software utilities", ["manual/utilities.md"]),
    ("Appendices", ["manual/messages.md", "manual/ascii.md"]),
]
PAGES = [p for _, pages in BOOK for p in pages]

PREAMBLE = r"""\documentclass[10pt,openany,oneside]{report}
\usepackage[paperwidth=170mm,paperheight=240mm,margin=20mm]{geometry}
\usepackage{fontspec,amssymb,longtable,array,booktabs,fvextra,fancyhdr,titlesec,tocloft,xcolor}
\usepackage[hidelinks,bookmarksnumbered,hypertexnames=false]{hyperref}
\IfFontExistsTF{TeX Gyre Schola}{\setmainfont{TeX Gyre Schola}}{\setmainfont{texgyreschola-regular.otf}[BoldFont=texgyreschola-bold.otf,ItalicFont=texgyreschola-italic.otf]}
\IfFontExistsTF{Menlo}{\setmonofont{Menlo}[Scale=0.82]}{}
\titleformat{\chapter}[display]{\LARGE\bfseries\centering}{\MakeUppercase{\chaptertitlename} \thechapter}{6pt}{}
\titlespacing*{\chapter}{0pt}{0pt}{24pt}
\titleformat{\section}{\Large\bfseries}{\thesection}{1em}{}
\setlength{\parindent}{0pt}
\setlength{\parskip}{6pt plus 2pt}
\setlength{\emergencystretch}{3em}
\setlength{\cftsecnumwidth}{3em}
\renewcommand{\thepart}{\arabic{part}}
\renewcommand{\thepage}{\ifnum\value{part}=0 I\else\thepart\fi-\arabic{page}}
\fancypagestyle{plain}{\fancyhf{}\fancyfoot[C]{\thepage}\renewcommand{\headrulewidth}{0pt}}
\pagestyle{plain}
\setcounter{tocdepth}{1}
\DefineVerbatimEnvironment{code}{Verbatim}{fontsize=\small,breaklines,xleftmargin=8mm}
\newcommand{\cover}[2]{\clearpage\pagecolor{black}\color{white}\thispagestyle{empty}%
  \vspace*{18mm}{\fontsize{30}{38}\selectfont\bfseries\raggedright #1\par}\vfill
  {\large #2\par}\clearpage\nopagecolor\color{black}}
\newcommand{\bookpart}[1]{\clearpage\refstepcounter{part}\setcounter{page}{1}%
  \addcontentsline{toc}{part}{PART \thepart: #1}\cover{#1}{PART \thepart}}
\begin{document}
\pagenumbering{arabic}
\renewcommand{\thepage}{\ifnum\value{part}=0 I\else\thepart\fi-\arabic{page}}
\cover{CamelForth/5801\\Reference\\Manual}{Forth for the Sharp LH5801 and the PC-1500}
\thispagestyle{empty}
\vspace*{\fill}
\textbf{Copyright Notice}\par
CamelForth is Copyright \textcopyright{} 1994, 1995 Bradford J. Rodriguez. Port and manual: Copyright \textcopyright{} 2026 Lionel Tchernatinsky (lionel@tchernatins.ky). License: GPL-3.0-or-later.\par
\textbf{Disclaimer}\par
This manual comes with no warranty.\par
\clearpage
\setcounter{page}{1}
\tableofcontents
"""

SPECIAL = {"\\": r"\textbackslash{}", "{": r"\{", "}": r"\}", "$": r"\$",
           "&": r"\&", "#": r"\#", "%": r"\%", "_": r"\_",
           "^": r"\textasciicircum{}", "~": r"\textasciitilde{}",
           "<": r"\textless{}", ">": r"\textgreater{}", "|": r"\textbar{}",
           '"': r"\textquotedbl{}", "'": r"\textquotesingle{}",
           "-": "-{}", "`": r"\textasciigrave{}",
           "\u25c0": r"\ensuremath{\blacktriangleleft}",
           "\u25b6": r"\ensuremath{\blacktriangleright}",
           "\u2190": r"\ensuremath{\leftarrow}",
           "\u2192": r"\ensuremath{\rightarrow}",
           "\u2191": r"\ensuremath{\uparrow}",
           "\u2193": r"\ensuremath{\downarrow}"}


def esc(text):
    return "".join(SPECIAL.get(c, c) for c in text)


def slug(title):
    """The anchor that a Markdown viewer gives to a heading."""
    title = re.sub(r"[^\w\- ]", "", title.lower())
    return title.replace(" ", "-")


INLINE = re.compile(r"``\s?(.+?)\s?``|`([^`]*)`|\*\*(.+?)\*\*|\[([^\]]+)\]\(([^)]+)\)|(?<![\w*])\*(imm)\*(?![\w*])")


def inline(text, page):
    text = text.replace("***imm***", "*imm*").replace("&quot", "")
    out, pos = [], 0
    for m in INLINE.finditer(text):
        out.append(esc(text[pos:m.start()]))
        pos = m.end()
        code = m.group(1) if m.group(1) is not None else m.group(2)
        if code is not None:
            # allow a line break after a separator in a long name
            body = re.sub(r"([/.=,:])", r"\1\\allowbreak{}", esc(code))
            out.append(r"\texttt{" + body + "}")
        elif m.group(3) is not None:
            out.append(r"\textbf{" + inline(m.group(3), page) + "}")
        elif m.group(6) is not None:
            out.append(r"\textit{" + inline(m.group(6), page) + "}")
        else:
            out.append(link(m.group(4), m.group(5), page))
    out.append(esc(text[pos:]))
    return "".join(out)


def link(label, url, page):
    text = inline(label, page)
    if "://" in url:
        return r"\href{" + url.replace("#", r"\#").replace("%", r"\%") + "}{" + text + "}"
    path, _, anchor = url.partition("#")
    target = os.path.normpath(os.path.join(os.path.dirname(page), path)) if path else page
    if target not in PAGES:
        return text  # a file that is not in the book
    key = target + ("#" + anchor if anchor else "")
    return (r"\hyperref[" + key.replace("#", ":") + "]{" + text +
            r"} (page \pageref*{" + key.replace("#", ":") + "})")


def cells(line):
    parts = re.split(r"(?<!\\)\|", line.strip())[1:-1]
    return [p.strip().replace("\\|", "|") for p in parts]


def table(rows, page):
    head, body = cells(rows[0]), [cells(r) for r in rows[2:]]
    n = len(head)
    # column widths: a narrow column holds its longest word, the other
    # columns share the rest by the length of their longest cell
    cols = [[r[i] for r in [head] + body if i < len(r)] for i in range(n)]
    word = [max((len(w) for c in col for w in c.replace("`", "").split()),
                default=1) for col in cols]
    need = [min(0.5, (w + 2) / 80) for w in word]
    size = [min(60, max(len(c) for c in col)) for col in cols]
    rest = max(0.0, 1.0 - sum(need))
    width = [d + rest * s / max(1, sum(size)) for d, s in zip(need, size)]
    spec = "".join(
        r">{\raggedright\arraybackslash}p{\dimexpr %.3f\linewidth-2\tabcolsep\relax}"
        % (w / sum(width)) for w in width)

    def row(r, bold=False):
        r = (r + [""] * n)[:n]
        fmt = r"\textbf{%s}" if bold else "%s"
        return " & ".join(fmt % inline(c, page) for c in r) + r" \\"

    size_cmd = r"\footnotesize" if n > 4 else r"\small"
    return "\n".join(
        [r"{" + size_cmd, r"\begin{longtable}{@{}" + spec + "@{}}", r"\toprule",
         row(head, True), r"\midrule", r"\endhead"] +
        [row(r) for r in body] + [r"\bottomrule", r"\end{longtable}}"])


ITEM = re.compile(r"^( *)([-*]|\d+\.) +(.*)$")


def convert(page, work):
    with open(os.path.join(DOCS, page), encoding="utf-8") as f:
        lines = f.read().split("\n")
    out, lists, seen, i = [], [], {}, 0

    def close(indent=-1):
        while lists and lists[-1][0] > indent:
            out.append(r"\end{%s}" % lists.pop()[1])

    while i < len(lines):
        line = lines[i]
        line = re.sub(r"^> (?=\*\*)", "", line)  # a quoted note
        stripped = line.strip()
        if stripped.startswith("<!--"):
            include = re.match(r"<!-- include: (\S+) -->", stripped)
            if include:
                path = os.path.join(DOCS, os.path.dirname(page), include.group(1))
                with open(path, encoding="utf-8") as f:
                    out += [r"\begin{code}", f.read().rstrip(), r"\end{code}"]
            i += 1
            continue
        if stripped.startswith("```"):
            margin = len(line) - len(line.lstrip())
            if not margin:
                close()
            i += 1
            out.append(r"\begin{code}")
            while not lines[i].strip().startswith("```"):
                out.append(lines[i][margin:])
                i += 1
            out.append(r"\end{code}")
            i += 1
            continue
        heading = re.match(r"^(#{1,4}) +(.*)$", line)
        item = ITEM.match(line)
        if heading:
            close()
            level, title = len(heading.group(1)), heading.group(2)
            command = ["chapter", "section", "subsection", "subsubsection"][level - 1]
            plain = title.replace("`", "")
            anchor = slug(plain)
            count = seen.get(anchor, 0)
            seen[anchor] = count + 1
            if count:
                anchor += "-%d" % count
            shown = re.sub(r"^\d+\. ", "", title)
            out.append(r"\%s{%s}" % (command, inline(shown, page)))
            if level == 1:
                out.append(r"\label{%s}" % page)
            out.append(r"\label{%s:%s}" % (page, anchor))
        elif stripped.startswith("|"):
            close()
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                rows.append(lines[i])
                i += 1
            out.append(table(rows, page))
            continue
        elif item:
            indent = len(item.group(1))
            kind = "enumerate" if item.group(2)[0].isdigit() else "itemize"
            close(indent)
            if not lists or lists[-1][0] < indent:
                lists.append((indent, kind))
                out.append(r"\begin{%s}" % kind)
                if kind == "enumerate":
                    start = int(item.group(2)[:-1])
                    if start != 1:
                        out.append(r"\setcounter{enum%s}{%d}" % (
                            "i" * sum(k == kind for _, k in lists), start - 1))
            out.append(r"\item{} " + inline(item.group(3), page))
        elif stripped == "---":
            close()
        elif not stripped:
            out.append("")
        else:
            if lists and not line.startswith(" ") and not lines[i - 1].strip():
                close()
            out.append(inline(stripped, page))
        i += 1
    close()
    return "\n".join(out)


def latex(work):
    out = [PREAMBLE]
    for title, pages in BOOK:
        if title == "Appendices":
            out.append(r"\clearpage\appendix\setcounter{page}{1}" + "\n" +
                       r"\renewcommand{\thepage}{A-\arabic{page}}" + "\n" +
                       r"\addcontentsline{toc}{part}{Appendices}")
        elif title:
            out.append(r"\bookpart{%s}" % esc(title))
        out.extend(convert(p, work) for p in pages)
    out.append(r"\end{document}")
    return "\n\n".join(out) + "\n"


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if not shutil.which("xelatex"):
        sys.exit("mkmanual: xelatex not found")
    pdf = os.path.abspath(sys.argv[1])
    work = os.path.splitext(pdf)[0] + ".tex.d"
    os.makedirs(work, exist_ok=True)
    with open(os.path.join(work, "manual.tex"), "w", encoding="utf-8") as f:
        f.write(latex(work))
    cmd = ["xelatex", "-interaction=nonstopmode", "-halt-on-error", "manual.tex"]
    for _ in range(3):  # contents and page references settle in three runs
        run = subprocess.run(cmd, cwd=work, capture_output=True, text=True,
                             errors="replace")
        if run.returncode:
            sys.exit("mkmanual: xelatex failed\n" + run.stdout[-3000:])
    shutil.copyfile(os.path.join(work, "manual.pdf"), pdf)
    print(pdf)


if __name__ == "__main__":
    main()
