#!/usr/bin/env python3
"""Reads Sondes-Collisions's report (sondes_collisions.asm) from the A1200 or from BAE.

    python3 -I coll_read.py sondes-collisions-avec-1.txt

For each resolution, the sweep of the single point: where CLXDAT's bit 0 was set (the point compared, against the
even planes that match everywhere) and where its bit 1 was (compared against sprite 0), one character a position
(# set, . clear), then which share of the positions set each bit, and its period. Compared at every point: every
position; at every second super high resolution point: every second position in super high resolution; once per low
resolution point: every fourth there and every second in high resolution. The first trial of each resolution, without
the point, should set neither bit.
"""
import sys

NAMES = ('low resolution', 'high resolution', 'super high resolution')


def period(places):
    """The pattern's period over the run of places (sorted): 1 every place, 2 every second, 4 every fourth, 0 other."""
    if len(places) < 2:
        return 0
    steps = {b - a for a, b in zip(places, places[1:])}
    return steps.pop() if len(steps) == 1 else 0


def main():
    trials = []
    for line in open(sys.argv[1], encoding='latin-1'):
        f = line.split()
        if len(f) == 5 and f[0] == 'C':
            trials.append((int(f[1]), int(f[2]), int(f[3].lstrip('$'), 16), int(f[4])))
    if not trials:
        sys.exit('no trial in the report')
    for r in range(3):
        rows = [t for t in trials if t[0] == r]
        control = [t for t in rows if t[1] < 0]
        sweep = sorted(t for t in rows if t[1] >= 0)
        print('%s: %d positions (%d to %d)' % (NAMES[r], len(sweep), sweep[0][1], sweep[-1][1]))
        for t in control:
            print('   without the point: CLXDAT $%04X (bits 0 and 1 %s)' % (t[2], 'clear' if t[2] & 3 == 0 else 'SET'))
        for bit, what in ((0, 'compared'), (1, 'against sprite 0')):
            on = [t[1] for t in sweep if t[2] >> bit & 1]
            print('   bit %d (%s): %s' % (bit, what, ''.join('#' if t[2] >> bit & 1 else '.' for t in sweep)))
            if on:
                p = period(on)
                print('      set at %d of the positions from %d to %d; %s' % (
                    len(on), on[0], on[-1], 'every position' if p == 1 else 'every %d positions' % p if p else
                    'no single period'))
            else:
                print('      never set')


if __name__ == '__main__':
    main()
