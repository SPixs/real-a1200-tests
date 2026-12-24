#!/usr/bin/env python3
"""compare.py: an emulator's run of a timing program against the real A1200's, row by row.

    python3 tools/compare.py results/bare/51-chrono-loops-1.txt my-run.txt
    python3 tools/compare.py results/blizzard/43-chrono-loops-1.txt my-run.txt --all

Both files are what the program itself writes (ChronoAcces, ChronoEcarts, ChronoEcarts2). For each test the least of its runs is
compared: a row is right when it is within 2 %, or within a quarter of a processor clock a turn. The CPU's clock is taken from
the real file's folder (bare: 14.19 MHz, blizzard: 28.38 MHz); --mhz N forces it. Python 3, nothing else."""
import argparse
import os
import re

E_CLOCK = 709379


def read(path):
    rows = {}
    for line in open(path, encoding="latin1"):
        m = re.match(r"(.{30}) *(\d+) +(\d+) +(\d+)\s*$", line.replace("\r", ""))
        if m:
            rows[m[1].strip()] = (int(m[2]), int(m[3]), int(m[4]))
    return rows


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("real")
    ap.add_argument("mine")
    ap.add_argument("--all", action="store_true", help="every row, not only those that differ")
    ap.add_argument("--mhz", type=float)
    a = ap.parse_args()
    mhz = a.mhz or (28.37516 if "blizzard" in os.path.abspath(a.real) else 14.18758)
    real, mine = read(a.real), read(a.mine)
    names = [n for n in real if n in mine]
    right = 0
    print("%-32s %10s %10s %8s" % ("clocks a turn", "real", "yours", "gap"))
    for n in names:
        each = mhz * 1e6 / E_CLOCK / (real[n][0] or 16384)
        r, m = real[n][1] * each, mine[n][1] * each
        ok = abs(m - r) <= max(0.02 * r, 0.25)
        right += ok
        if a.all or not ok:
            print("%-32s %10.2f %10.2f %+7.1f%%%s" % (n, r, m, 100 * (m / r - 1), "" if ok else "  *"))
    print("%d rows of %d right; %d of the real machine's rows are not in your file" % (right, len(names), len(real) - len(names)))


if __name__ == "__main__":
    main()
