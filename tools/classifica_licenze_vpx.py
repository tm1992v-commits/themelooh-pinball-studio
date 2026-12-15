#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Classify the licence of every source file of a Visual Pinball X checkout (offline, read only).

Categories (see docs/licensing/LICENSE_AUDIT.md):
  A  first line contains "license:GPLv3+"            -> may be translated into our code
  B  another explicit licence in the first 15 lines  -> read that licence before any use
  C  no licence marker (old "MAME-like" VPX licence) -> EXCLUDED (no commercial use)
  E  file inside third-party/                        -> own licence, not imported
Usage: python3 tools/classifica_licenze_vpx.py VPX_DIR OUT.csv
Writes a CSV (path,category,marker) and prints a summary by folder.
"""
import csv, os, re, sys

EXT = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".inl", ".fx", ".fxh", ".glsl", ".hlsl", ".sc", ".sh",
       ".vert", ".frag", ".comp", ".cs", ".vbs", ".py", ".js", ".mm", ".m", ".java", ".kt", ".cmake"}
ALTRA = re.compile(r"(SPDX-License-Identifier:\s*\S+|license\s*:\s*[A-Za-z0-9.+-]+|\b(MIT|BSD|Apache|zlib|MPL|LGPL|"
                   r"GPL|Boost|Unlicense|public domain|CC0)\b[^\n]{0,40}licen[cs]e)", re.I)


def classifica(radice, rel):
    if rel.split("/")[0] == "third-party":
        return "E", "third-party"
    try:
        with open(os.path.join(radice, rel), encoding="utf-8", errors="replace") as f:
            righe = [f.readline() for _ in range(15)]
    except OSError as e:
        return "D", "unreadable: %s" % e
    prima = righe[0].lstrip("﻿").strip()
    if "license:GPLv3+" in prima:
        return "A", prima[:80]
    m = ALTRA.search("".join(righe))
    if m:
        return "B", m.group(0).strip()[:80]
    return "C", ""


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    radice, uscita = sys.argv[1], sys.argv[2]
    righe = []
    for d, dirs, files in os.walk(radice):
        dirs[:] = sorted(x for x in dirs if x != ".git")
        for n in sorted(files):
            if os.path.splitext(n)[1].lower() in EXT:
                rel = os.path.relpath(os.path.join(d, n), radice).replace(os.sep, "/")
                righe.append((rel,) + classifica(radice, rel))
    with open(uscita, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["path", "category", "marker"])
        w.writerows(righe)
    somma = {}
    for rel, cat, _ in righe:
        parti = rel.split("/")
        chiave = "/".join(parti[:2]) if len(parti) > 2 else parti[0]
        somma.setdefault(chiave, {}).setdefault(cat, 0)
        somma[chiave][cat] += 1
    for k in sorted(somma):
        print("%-28s %s" % (k, " ".join("%s=%d" % (c, somma[k][c]) for c in sorted(somma[k]))))
    tot = {}
    for _, cat, _ in righe:
        tot[cat] = tot.get(cat, 0) + 1
    print("TOTAL", len(righe), " ".join("%s=%d" % (c, tot[c]) for c in sorted(tot)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
