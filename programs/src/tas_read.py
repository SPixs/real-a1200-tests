#!/usr/bin/env python3
"""Reads Sondes-TAS's report (sondes_tas.asm) from the A1200 or from BAE.

    python3 -I tas_read.py sondes-tas-avec-12.txt

Per display, how many trials made each TAS's write and what TAS read; then each trial that did not as BAE predicts
(BAE's A1200: TAS reads 0 from a write-only register on AGA, both writes always made: flags 4, ADKCONR $0080, the chip
byte $80), with its beam position (line, colour clock). The byte TAS read from ADKCON, when its byte was written: bits
0 to 6 from ADKCONR (the byte written, bit 7 set, on both halves of the word: ADKCONR's bits 8 to 14 are the byte's
bits 0 to 6), bit 7 from the flag N; when not, only N and Z tell it. Another word in ADKCONR (not a byte with bit 7 set
on both halves) is told apart: the A500's TAS writes the chip bus's last word, not its byte (vAmigaTS, TAS1).
"""
import sys
from collections import Counter

DISPLAYS = ('none', '4 lores planes', '6 lores planes', '4 hires planes')


def n_z(flags):
    """What the flags N and Z say of the byte TAS read."""
    if flags & 4:
        return '0'
    return '$80-$FF' if flags & 8 else '$01-$7F'


def read_byte(flags, adkconr):
    """The byte TAS read from ADKCON: $XX when its byte was written, else what N and Z say."""
    b = adkconr & 0xFF
    if adkconr and b & 0x80 and adkconr == ((b & 0x7F) << 8 | b):
        return '$%02X' % ((adkconr & 0x7F) | (0x80 if flags & 8 else 0))
    if adkconr:
        return 'another word written ($%04X), read %s' % (adkconr, n_z(flags))
    return 'not written, read %s' % n_z(flags)


def main():
    trials, ctrl = [], None
    for line in open(sys.argv[1], encoding='latin-1'):
        f = line.split()
        if f and f[0] == 'T' and len(f) == 8:
            trials.append(tuple(int(x) for x in f[1:]))
        elif f and f[0] == 'F' and len(f) == 2:
            ctrl = int(f[1])
    if not trials:
        sys.exit('no trial in the report')
    odd = []
    for d in range(4):
        rows = [t for t in trials if t[0] == d]
        adk = Counter((t[3], t[4]) for t in rows)
        chip = Counter((t[5], t[6]) for t in rows)
        print('%-15s %3d trials' % (DISPLAYS[d], len(rows)))
        print('   TAS on ADKCON (flags, ADKCONR after): %s'
              % ', '.join('%d/$%04X x%d' % (a, b, n) for (a, b), n in sorted(adk.items())))
        print('   TAS on chip memory (flags, byte after): %s'
              % ', '.join('%d/$%02X x%d' % (a, b, n) for (a, b), n in sorted(chip.items())))
        got = Counter(read_byte(t[3], t[4]) for t in rows)
        print('   the byte TAS read from ADKCON: %s' % ', '.join('%s x%d' % (k, n) for k, n in sorted(got.items())))
        odd += [t for t in rows if (t[3], t[4], t[5], t[6]) != (4, 0x80, 4, 0x80)]
    print('Fast RAM control: %s' % ('no Fast RAM' if ctrl == -1 else '%s of 16 written' % ctrl))
    print('%d trials not as BAE predicts' % len(odd))
    for t in odd[:40]:
        print('   display %d delay %3d line $%02X colour clock $%02X: ADKCON %d/$%04X, chip %d/$%02X'
              % (t[0], t[1], t[2] >> 8, t[2] & 0xFF, t[3], t[4], t[5], t[6]))


if __name__ == '__main__':
    main()
