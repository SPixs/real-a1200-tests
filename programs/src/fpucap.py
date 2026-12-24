# fpucap.py: Capture-68882's operations, inputs and probes, and the comparison of two runs (6 December 2026).
# The Amiga program (fpucap.asm) only executes: each input record names an operation (a routine of fpucap_ops.s),
# an FPCR, a data register's value and two extended operands; it writes the results and FPSR. Its probes
# (fpucap_probes.s) are run in supervisor mode with the exception vectors caught: each records the exceptions taken,
# the stacked frames, the registers, and the 68882's FSAVE frame before and after.
#   python3 -I fpucap.py build OUTDIR              fpucap_ops.s, fpucap_probes.s, capture.in, capture.idx
#   python3 -I fpucap.py compare IDX A.bin B.bin   the two runs' results, operation by operation
#   python3 -I fpucap.py probes LIST A.bin [B.bin] the probes' records, side by side
import os
import random
import struct
import sys

REC_IN, REC_OUT, REC_PROBE = 40, 32, 768

# The operations, in order (their index is the record's first word). kind: the input's class (see inputs()).
MONADIC = [('fmove', 0x00, 'any'), ('fint', 0x01, 'wide'), ('fsinh', 0x02, 'hyp'), ('fintrz', 0x03, 'wide'),
           ('fsqrt', 0x04, 'pos'), ('flognp1', 0x06, 'lnp1'), ('fetoxm1', 0x08, 'exp'), ('ftanh', 0x09, 'hyp'),
           ('fatan', 0x0A, 'wide'), ('fasin', 0x0C, 'unit'), ('fatanh', 0x0D, 'unit'), ('fsin', 0x0E, 'trig'),
           ('ftan', 0x0F, 'trig'), ('fetox', 0x10, 'exp'), ('ftwotox', 0x11, 'exp'), ('ftentox', 0x12, 'exp'),
           ('flogn', 0x14, 'log'), ('flog10', 0x15, 'log'), ('flog2', 0x16, 'log'), ('fabs', 0x18, 'any'),
           ('fcosh', 0x19, 'hyp'), ('fneg', 0x1A, 'any'), ('facos', 0x1C, 'unit'), ('fcos', 0x1D, 'trig'),
           ('fgetexp', 0x1E, 'wide'), ('fgetman', 0x1F, 'wide'), ('ftst', 0x3A, 'any')]
DYADIC = [('fdiv', 'any2'), ('fmod', 'mod'), ('fadd', 'any2'), ('fmul', 'any2'), ('fsgldiv', 'any2'),
          ('frem', 'mod'), ('fscale', 'scalex'), ('fsglmul', 'any2'), ('fsub', 'any2'), ('fcmp', 'any2')]
KSTATIC = [-64, -18, -17, -16, -5, -1, 0, 1, 2, 5, 16, 17, 18, 63]


def operations():
    ops = []  # (name, asm lines, kind)
    for n, _, kind in MONADIC:
        ops.append((n, ['ftst.x (a0)' if n == 'ftst' else '%s.x (a0),fp0' % n], kind))
    ops.append(('fsincos', ['moveq #3,d1', 'fsincos.x (a0),fp1:fp0'], 'trig'))
    for n, kind in DYADIC:
        ops.append((n, ['%s.x (a0),fp0' % n], kind))
    for size, kind in (('l', 'int32'), ('w', 'int16'), ('b', 'int8'), ('s', 'single'), ('d', 'double')):
        ops.append(('fscale.' + size, ['fscale.%s (a0),fp0' % size], kind))
    ops.append(('fmove.p in', ['fmove.p (a0),fp0'], 'packed'))
    ops.append(('fadd.p in', ['fadd.p (a0),fp0'], 'packed'))
    ops.append(('fmove.p out {d0}', ['moveq #0,d1', 'fmove.p fp0,(a1){d0}'], 'pkout_dyn'))
    for k in KSTATIC:
        ops.append(('fmove.p out {#%d}' % k, ['moveq #0,d1', 'fmove.p fp0,(a1){#%d}' % k], 'pkout'))
    for size in 'lwbsd':
        ops.append(('fmove.%s out' % size, ['moveq #0,d1', 'fmove.%s fp0,(a1)' % size], 'out'))
    for c in range(64):
        ops.append(('fmovecr #$%02x' % c, ['fmovecr #$%02x,fp0' % c], 'none'))
    return ops


# ---- extended numbers: (sign, exponent, mantissa with its explicit bit) ----

def ext(s, e, m):
    return struct.pack('>HHQ', (s << 15) | e, 0, m)


def unpack_ext(b):
    se, _, m = struct.unpack('>HHQ', b)
    return se >> 15, se & 0x7FFF, m


SPECIAL = [(0, 0, 0), (1, 0, 0), (0, 0x7FFF, 0), (1, 0x7FFF, 0),           # zeros, infinities
           (0, 0x7FFF, 0xC000000000000000), (0, 0x7FFF, 0xA000000000000000),  # QNaN, SNaN
           (0, 0, 1), (0, 0, 0x7FFFFFFFFFFFFFFF), (0, 0, 0x8000000000000000),  # denormals, pseudo-denormal
           (0, 1, 0x8000000000000000), (0, 0x7FFE, 0xFFFFFFFFFFFFFFFF),        # smallest, largest normals
           (0, 0x3FFF, 0x4000000000000000), (0, 0x3FFF, 0),                    # unnormal 0.5, unnormal zero
           (0, 0x7FFF, 0x4000000000000000), (0, 0x7FFF, 0x0000000000000001),   # pseudo-NaN forms
           (0, 0x3FFF, 0x8000000000000000), (1, 0x3FFF, 0x8000000000000000),   # 1, -1
           (0, 0x3FFE, 0x8000000000000000), (0, 0x4000, 0x8000000000000000),   # 0.5, 2
           (0, 0x3FFD, 0xAAAAAAAAAAAAAAAB), (1, 0x400D, 0xB17217F7D1CF79AC)]   # 1/3, -16384*ln2 ~ -11356.5

PI = ('3.14159265358979323846264338327950288419716939937510582097494459230781640628620899862803482534211706798214'
      '8086513282306647093844609550582231725359408128481117450284102701938521105559644622948954930381964428810975')


def frac_to_ext(num, den):
    """num/den > 0 rounded to nearest on 64 bits."""
    e = num.bit_length() - den.bit_length()
    if (num << max(0, -e)) < (den << max(0, e)):
        e -= 1
    # mantissa = num/den * 2^(63-e)
    sh = 63 - e
    q, r = divmod(num << sh, den) if sh >= 0 else divmod(num, den << -sh)
    if 2 * r > den or (2 * r == den and q & 1):
        q += 1
    if q >> 64:
        q >>= 1
        e += 1
    return e + 0x3FFF, q


def pi_frac():
    d = PI.replace('.', '')
    return int(d), 10 ** (len(d) - 1)


def rnd_normal(r, emin, emax, sign=None):
    s = r.getrandbits(1) if sign is None else sign
    return (s, r.randint(emin, emax), (1 << 63) | r.getrandbits(63))


def inputs(r, kind):
    """One source operand (12 bytes) and, for the dyadic ones, a destination (12 bytes), and d0."""
    B = 0x3FFF
    d0 = 0
    dst = ext(0, B, 1 << 63)

    def pick(weights):
        x = r.random()
        for w, f in weights:
            if x < w:
                return f()
            x -= w
        return weights[-1][1]()
    if kind == 'none':
        return ext(0, 0, 0), dst, d0
    if kind == 'any':
        src = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.1, lambda: (r.getrandbits(1), 0, r.getrandbits(64))),
                    (0.05, lambda: (r.getrandbits(1), r.randint(1, 0x7FFE), r.getrandbits(63))),  # unnormals
                    (0.75, lambda: rnd_normal(r, 1, 0x7FFE))])
    elif kind == 'wide':
        src = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.6, lambda: rnd_normal(r, B - 10, B + 70)),
                    (0.3, lambda: rnd_normal(r, 1, 0x7FFE))])
    elif kind == 'pos':
        src = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.05, lambda: (0, 0, r.getrandbits(64))),
                    (0.85, lambda: rnd_normal(r, 1, 0x7FFE, 0))])
    elif kind == 'unit':
        src = pick([(0.05, lambda: SPECIAL[r.randrange(len(SPECIAL))]),
                    (0.1, lambda: (r.getrandbits(1), B - 1, (1 << 64) - 1 - r.getrandbits(r.randint(1, 40)))),  # near 1
                    (0.1, lambda: rnd_normal(r, B, B + 3)),                                                        # outside
                    (0.75, lambda: rnd_normal(r, B - 70, B - 1))])
    elif kind == 'trig':
        def near_pi():
            k = r.choice([1, 2, 3, 4, 7, 100, 12345, 1 << 20, 1 << 40, r.getrandbits(r.randint(2, 60))]) or 1
            n, d = pi_frac()
            e, m = frac_to_ext(n * k, d * 2)
            m = max(1 << 63, min((1 << 64) - 1, m + r.randint(-3, 3)))
            return (r.getrandbits(1), e, m)
        src = pick([(0.05, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.15, near_pi),
                    (0.15, lambda: rnd_normal(r, B - 40, B - 1)), (0.4, lambda: rnd_normal(r, B - 1, B + 5)),
                    (0.2, lambda: rnd_normal(r, B + 5, B + 63)), (0.05, lambda: rnd_normal(r, B + 63, 0x7FFE))])
    elif kind == 'exp':
        src = pick([(0.05, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.2, lambda: rnd_normal(r, B - 70, B - 1)),
                    (0.55, lambda: rnd_normal(r, B - 1, B + 12)), (0.15, lambda: rnd_normal(r, B + 12, B + 14)),
                    (0.05, lambda: rnd_normal(r, B + 14, B + 40))])
    elif kind == 'hyp':
        src = pick([(0.05, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.25, lambda: rnd_normal(r, B - 70, B - 1)),
                    (0.5, lambda: rnd_normal(r, B - 1, B + 12)), (0.2, lambda: rnd_normal(r, B + 12, B + 16))])
    elif kind == 'log':
        src = pick([(0.05, lambda: SPECIAL[r.randrange(len(SPECIAL))]),
                    (0.2, lambda: (0, B, (1 << 63) | r.getrandbits(r.randint(1, 40)))),                  # 1 + a little
                    (0.1, lambda: (0, B - 1, (1 << 64) - 1 - r.getrandbits(r.randint(1, 40)))),         # 1 - a little
                    (0.05, lambda: rnd_normal(r, 1, 0x7FFE, 1)), (0.05, lambda: (0, 0, r.getrandbits(64))),
                    (0.55, lambda: rnd_normal(r, 1, 0x7FFE, 0))])
    elif kind == 'lnp1':
        src = pick([(0.05, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.3, lambda: rnd_normal(r, B - 70, B - 1)),
                    (0.1, lambda: (1, B - 1, (1 << 64) - 1 - r.getrandbits(r.randint(1, 40)))),         # near -1
                    (0.05, lambda: rnd_normal(r, B, B + 3, 1)), (0.5, lambda: rnd_normal(r, B - 1, B + 200, 0))])
    elif kind in ('any2', 'mod', 'scalex'):
        if kind == 'any2':
            src = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.05, lambda: (r.getrandbits(1), 0, r.getrandbits(64))),
                        (0.05, lambda: (r.getrandbits(1), r.randint(1, 0x7FFE), r.getrandbits(63))),
                        (0.4, lambda: rnd_normal(r, B - 30, B + 30)), (0.4, lambda: rnd_normal(r, 1, 0x7FFE))])
            dd = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.5, lambda: rnd_normal(r, B - 30, B + 30)),
                       (0.4, lambda: rnd_normal(r, 1, 0x7FFE))])
        elif kind == 'mod':
            src = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.9, lambda: rnd_normal(r, B - 40, B + 40))])
            dd = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]),
                       (0.9, lambda: (lambda e: rnd_normal(r, e, min(0x7FFE, e + 5 + r.choice([5, 20, 64, 70, 200]))))(
                           max(1, min(0x7FF0, src[1] - 5))))])
        else:
            src = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.6, lambda: rnd_normal(r, B - 2, B + 14)),
                        (0.3, lambda: rnd_normal(r, B + 14, B + 40))])
            dd = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.9, lambda: rnd_normal(r, 1, 0x7FFE))])
        return ext(*src), ext(*dd), d0
    elif kind in ('int32', 'int16', 'int8', 'single', 'double'):
        dd = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.1, lambda: (r.getrandbits(1), 0, r.getrandbits(64))),
                   (0.8, lambda: rnd_normal(r, 1, 0x7FFE))])
        if kind == 'int32':
            v = pick([(0.4, lambda: r.randint(-100, 100)), (0.3, lambda: r.choice([1, -1]) * r.randint(100, 40000)),
                      (0.2, lambda: r.randint(-2 ** 31, 2 ** 31 - 1)),
                      (0.1, lambda: r.choice([0, 16383, 16384, -16383, -16384, 32767, 32768, -32768, 2 ** 31 - 1, -2 ** 31]))])
            b = struct.pack('>i', v)
        elif kind == 'int16':
            b = struct.pack('>h', r.randint(-32768, 32767) if r.random() < 0.5 else r.randint(-300, 300))
        elif kind == 'int8':
            b = struct.pack('>b', r.randint(-128, 127))
        elif kind == 'single':
            b = struct.pack('>I', pick([(0.6, lambda: (r.getrandbits(1) << 31) | (r.randint(110, 145) << 23) | r.getrandbits(23)),
                                        (0.4, lambda: r.getrandbits(32))]))
        else:
            b = struct.pack('>Q', pick([(0.6, lambda: (r.getrandbits(1) << 63) | (r.randint(1000, 1050) << 52) | r.getrandbits(52)),
                                        (0.4, lambda: r.getrandbits(64))]))
        return b + bytes(12 - len(b)), ext(*dd), d0
    elif kind == 'packed':
        def digits(n):
            return [r.randint(0, 9) for _ in range(n)]

        def pk(sm, se, e3, intd, frac, e4=0):
            w0 = (sm << 31) | (se << 30) | (e3[0] << 24) | (e3[1] << 20) | (e3[2] << 16) | (e4 << 12) | intd
            w1 = w2 = 0
            for i, d in enumerate(frac[:8]):
                w1 |= d << (28 - 4 * i)
            for i, d in enumerate(frac[8:16]):
                w2 |= d << (28 - 4 * i)
            return struct.pack('>III', w0, w1, w2)

        def ordinary():
            e = r.randint(0, 999) if r.random() < 0.4 else r.randint(0, 30)
            frac = digits(16)
            if r.random() < 0.2:
                cut = r.randint(0, 16)
                frac = frac[:cut] + [0] * (16 - cut)
            return pk(r.getrandbits(1), r.getrandbits(1), [e // 100, e // 10 % 10, e % 10], r.randint(0, 9), frac)

        def odd():
            c = r.randrange(6)
            if c == 0:  # infinity, NaN
                return struct.pack('>III', (r.getrandbits(1) << 31) | 0x7FFF0000, 0, 0) if r.random() < 0.5 else \
                    struct.pack('>III', 0x7FFF0000, r.getrandbits(32) | 0x40000000, r.getrandbits(32))
            if c == 1:  # zero, with an exponent
                return pk(r.getrandbits(1), r.getrandbits(1), digits(3), 0, [0] * 16)
            if c == 2:  # the fourth exponent digit, written only
                e = r.randint(0, 999)
                return pk(r.getrandbits(1), r.getrandbits(1), [e // 100, e // 10 % 10, e % 10], r.randint(0, 9), digits(16), r.randint(1, 15))
            if c == 3:  # digits above 9
                return pk(r.getrandbits(1), r.getrandbits(1), [r.randint(0, 15) for _ in range(3)], r.randint(0, 15),
                          [r.randint(0, 15) for _ in range(16)])
            if c == 4:  # the bits 29-28 and 11-4 set
                b = bytearray(ordinary())
                b[0] |= 0x30
                b[2] |= r.getrandbits(4)
                b[3] |= r.getrandbits(4) << 4
                return bytes(b)
            return pk(r.getrandbits(1), r.getrandbits(1), [9, 9, r.randint(0, 9)], 9, [9] * 16)  # near overflow
        b = odd() if r.random() < 0.25 else ordinary()
        dd = rnd_normal(r, B - 10, B + 10)
        return b, ext(*dd), d0
    elif kind in ('pkout', 'pkout_dyn', 'out'):
        src = ext(0, 0, 0)
        if kind == 'out':
            dd = pick([(0.15, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.5, lambda: rnd_normal(r, B - 5, B + 70)),
                       (0.35, lambda: rnd_normal(r, 1, 0x7FFE))])
        else:
            dd = pick([(0.1, lambda: SPECIAL[r.randrange(len(SPECIAL))]), (0.1, lambda: (r.getrandbits(1), 0, r.getrandbits(64))),
                       (0.5, lambda: rnd_normal(r, B - 200, B + 200)), (0.25, lambda: rnd_normal(r, B - 3400, B + 3400)),
                       (0.05, lambda: rnd_normal(r, 1, 0x7FFE))])
            if kind == 'pkout_dyn':
                d0 = pick([(0.6, lambda: r.randint(-64, 63) & 0xFFFFFFFF), (0.2, lambda: r.getrandbits(32)),
                           (0.2, lambda: (r.choice([0, 1, 17, 18, -17, -18, 63, -64]) & 0x7F) | (r.getrandbits(25) << 7))])
        return src, ext(*dd), d0
    else:
        raise ValueError(kind)
    return ext(*src), dst, d0


# FPCR: precision (bits 7-6: X, S, D) and rounding (bits 5-4: RN, RZ, RM, RP); the exceptions never enabled
MODES = [(p << 6) | (m << 4) for p in range(3) for m in range(4)]


def counts(fpcr, kind):
    if kind == 'none':
        return 1
    if fpcr == 0:
        return 1024
    if fpcr >> 6 == 0 or fpcr & 0x30 == 0:
        return 128
    return 48


def build(out):
    ops = operations()
    r = random.Random(20261206)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, 'fpucap_ops.s'), 'w') as f:
        f.write('; generated by fpucap.py: one routine per operation (a0 source, a1 output, d0, fp0 destination)\n')
        f.write('NOPS equ %d\n' % len(ops))
        f.write('optable:\n')
        for i in range(len(ops)):
            f.write('    dc.l op_%d\n' % i)
        for i, (n, lines, _) in enumerate(ops):
            f.write('op_%d:                         ; %s\n' % (i, n))
            for l in lines:
                f.write('    %s\n' % l)
            f.write('    rts\n')
    recs, idx = bytearray(), []
    for i, (n, _, kind) in enumerate(ops):
        for fpcr in MODES:
            if kind not in ('none',) and n.startswith('fmove.p out {#') and fpcr not in (0, 0x10, 0x20, 0x30):
                continue  # the packed output does not round to a precision
            num = counts(fpcr, kind)
            if n.startswith('fmove.p out {#'):
                num = max(1, num // 4)
            specials = [] if kind in ('none', 'packed', 'int32', 'int16', 'int8', 'single', 'double') else SPECIAL
            for j in range(num + len(specials)):
                src, dst, d0 = inputs(r, kind)
                if j >= num:
                    sp = ext(*specials[j - num])
                    if kind in ('pkout', 'pkout_dyn', 'out', 'scalex', 'mod', 'any2'):
                        dst = sp
                    else:
                        src = sp
                recs += struct.pack('>HHII', i, 0, fpcr, d0) + src + dst + bytes(4)
                idx.append(i)
    open(os.path.join(out, 'capture.in'), 'wb').write(recs)
    with open(os.path.join(out, 'capture.idx'), 'w') as f:
        for i, (n, _, kind) in enumerate(ops):
            f.write('%d\t%s\t%s\n' % (i, n, kind))
    build_probes(out)
    print(len(ops), 'operations,', len(recs) // REC_IN, 'records,', len(recs), 'bytes')


# ---- probes: an instruction (or a few) under the caught vectors ----
def build_probes(out):
    P = []  # (name, asm lines)
    for op in range(128):
        P.append(('opmode $%02x fp1,fp0' % op, ['dc.w $f200,$%04x' % ((1 << 10) | op)]))
    P.append(('opclass 001 $2400', ['dc.w $f200,$2400']))
    P.append(('opclass 001 $3c00', ['dc.w $f200,$3c00']))
    P.append(('fmove src format 111 (a0),fp0', ['dc.w $f210,$5c00']))
    P.append(('frestore null, then nothing', ['frestore nullframe']))
    E = [('OVFL', 0x1000, ['fmovem.x big,fp0', 'fmul.x fp0,fp0']),
         ('DZ', 0x0400, ['fmove.l #1,fp0', 'fdiv.x zero,fp0']),
         ('OPERR', 0x2000, ['fmove.l #-1,fp0', 'fsqrt.x fp0']),
         ('INEX2', 0x0200, ['fmove.l #1,fp0', 'fdiv.l #3,fp0']),
         ('SNAN', 0x4000, ['fmovem.x snan,fp1', 'fadd.x fp1,fp0']),
         ('UNFL', 0x0800, ['fmovem.x tiny,fp0', 'fmul.x fp0,fp0']),
         ('INEX1', 0x0100, ['fmove.p pk01,fp0'])]
    for name, en, body in E:
        P.append(('%s enabled, then FNOP' % name, ['fmove.l #$%04x,fpcr' % en] + body + ['moveq #1,d6', 'fnop', 'moveq #2,d6']))
    for name, en, body in E[:1]:
        P.append(('%s enabled, then nothing (FSAVE)' % name, ['fmove.l #$%04x,fpcr' % en] + body))
        P.append(('%s enabled, then FMOVE FPSR' % name, ['fmove.l #$%04x,fpcr' % en] + body + ['fmove.l fpsr,d5']))
        P.append(('%s enabled, then FMOVE FPCR' % name, ['fmove.l #$%04x,fpcr' % en] + body + ['fmove.l fpcr,d5']))
        P.append(('%s enabled, then FMOVEM' % name, ['fmove.l #$%04x,fpcr' % en] + body + ['fmovem.x fp2,scratch']))
        P.append(('%s enabled, then integer code, FNOP' % name,
                  ['fmove.l #$%04x,fpcr' % en] + body + ['moveq #1,d6', 'addq.l #1,d6', 'addq.l #1,d6', 'fnop']))
    P.append(('BSUN enabled, FCMP NaN, FBGT', ['fmove.l #$8000,fpcr', 'fmovem.x qnan,fp1', 'fcmp.x fp1,fp0',
                                                'fbgt.w bsun_taken', 'moveq #1,d6', 'bsun_taken: moveq #2,d7']))
    P.append(('OPERR enabled, FMOVE.L big to D5', ['fmove.l #$2000,fpcr', 'fmovem.x big,fp0', 'fmove.l fp0,d5', 'fnop']))
    P.append(('OVFL enabled, FMOVE.S big to D5', ['fmove.l #$1000,fpcr', 'fmovem.x big,fp0', 'fmove.s fp0,d5', 'fnop']))
    P.append(('FTRAPT', ['ftrapt']))
    P.append(('FSIN of a large argument, then FSAVE at once', ['fmovem.x big,fp1', 'fsin.x fp1,fp0']))
    # last: the transfers a register cannot hold (BAE: WinUAE's tester's answer; the real chip: unknown)
    P.append(('fmove.p fp0,d2{#17}', ['dc.w $f202,$6c11']))
    P.append(('fmove.p fp0,d2{d4}', ['dc.w $f202,$7c40']))
    P.append(('fmove.p fp0,d2{#17}, then FMOVE FPSR', ['dc.w $f202,$6c11', 'fmove.l fpsr,d5']))
    P.append(('fmove.p d2,fp0', ['dc.w $f202,$4c00']))
    P.append(('fmove.x fp0,d2', ['dc.w $f202,$6800']))
    P.append(('fmove.x d2,fp0', ['dc.w $f202,$4800']))
    P.append(('fmove.d fp0,d2', ['dc.w $f202,$7400']))
    P.append(('fmove.d d2,fp0', ['dc.w $f202,$5400']))
    P.append(('fmove.p fp0,a2{#17}', ['dc.w $f20a,$6c11']))
    P.append(('fmove.l fp0,a2', ['dc.w $f20a,$6000']))
    P.append(('fmove.l a2,fp0', ['dc.w $f20a,$4000']))
    P.append(('fmove.p fp0,(d16,pc){#17}', ['dc.w $f23a,$6c11,$0010']))
    P.append(('fmove.p fp0,#imm{#17}', ['dc.w $f23c,$6c11,0,0,0,0,0,0']))
    with open(os.path.join(out, 'fpucap_probes.s'), 'w') as f:
        f.write('; generated by fpucap.py: the probes, run in supervisor mode with the vectors caught\n')
        f.write('NPROBES equ %d\n' % len(P))
        f.write('probetable:\n')
        for i in range(len(P)):
            f.write('    dc.l pr_%d\n' % i)
        f.write('    dc.l 0\n')
        for i, (n, lines) in enumerate(P):
            f.write('pr_%d:                         ; %s\n' % (i, n))
            for l in lines:
                f.write('    %s\n' % l)
            f.write('    rts\n')
    with open(os.path.join(out, 'probes.lst'), 'w') as f:
        for i, (n, _) in enumerate(P):
            f.write('%d\t%s\n' % (i, n))


# ---- the comparison ----

def ulps(a, b):
    """The distance in units of the last place between two finite extended numbers of the same sign (else None)."""
    sa, ea, ma = unpack_ext(a)
    sb, eb, mb = unpack_ext(b)
    if sa != sb or ea == 0x7FFF or eb == 0x7FFF:
        return None

    def key(e, m):
        if m == 0:
            return 0
        while e > 0 and not m >> 63:  # unnormals to normal form
            m <<= 1
            e -= 1
        return (e << 64) + m if e else m
    return abs(key(ea, ma) - key(eb, mb))


def compare(idxf, fa, fb):
    names = {int(l.split('\t')[0]): l.split('\t')[1] for l in open(idxf)}
    ia = open(os.path.join(os.path.dirname(idxf), 'capture.in'), 'rb').read()
    A, Bb = open(fa, 'rb').read(), open(fb, 'rb').read()
    n = min(len(A), len(Bb)) // REC_OUT
    stats = {}
    for k in range(n):
        op = struct.unpack('>H', ia[k * REC_IN:k * REC_IN + 2])[0]
        a, b = A[k * REC_OUT:(k + 1) * REC_OUT], Bb[k * REC_OUT:(k + 1) * REC_OUT]
        st = stats.setdefault(op, {'n': 0, 'same': 0, 'fpsr': 0, 'u1': 0, 'u2': 0, 'far': 0, 'ex': []})
        st['n'] += 1
        if a == b:
            st['same'] += 1
            continue
        if a[:24] == b[:24]:
            st['fpsr'] += 1
        else:
            u = [ulps(a[o:o + 12], b[o:o + 12]) for o in (0, 12) if a[o:o + 12] != b[o:o + 12]]
            worst = None if None in u else max(u)
            if worst is not None and worst <= 1:
                st['u1'] += 1
            elif worst is not None and worst <= 2:
                st['u2'] += 1
            else:
                st['far'] += 1
        if len(st['ex']) < 3:
            st['ex'].append((k, ia[k * REC_IN + 4:k * REC_IN + 8].hex(), ia[k * REC_IN + 12:k * REC_IN + 36].hex(), a.hex(), b.hex()))
    tot = {'n': 0, 'same': 0}
    print('%-22s %7s %7s %6s %6s %6s %6s' % ('operation', 'tests', 'same', 'fpsr', '1ulp', '2ulp', 'other'))
    for op in sorted(stats):
        s = stats[op]
        tot['n'] += s['n']
        tot['same'] += s['same']
        if s['same'] != s['n']:
            print('%-22s %7d %7d %6d %6d %6d %6d' % (names[op], s['n'], s['same'], s['fpsr'], s['u1'], s['u2'], s['far']))
    print('TOTAL %d records, %d the same (%.2f %%); records compared: %d of %d and %d' %
          (tot['n'], tot['same'], 100.0 * tot['same'] / max(1, tot['n']), n, len(A) // REC_OUT, len(Bb) // REC_OUT))
    if os.environ.get('EXAMPLES'):
        for op in sorted(stats):
            for ex in stats[op]['ex']:
                print(names[op], *ex)


def probes(lst, fa, fb=None):
    names = [l.rstrip('\n').split('\t', 1)[1] for l in open(lst)]
    A = open(fa, 'rb').read()
    Bb = open(fb, 'rb').read() if fb else None

    def show(rec):
        pid, nexc = struct.unpack('>HH', rec[:4])
        addr = struct.unpack('>I', rec[632:636])[0]
        ex = []
        for i in range(min(nexc, 4)):
            e = rec[4 + 32 * i:36 + 32 * i]
            sr, pc, fv = struct.unpack('>HIH', e[:8])
            ex.append('v%d f%X pc%+d' % ((fv & 0xFFF) >> 2, fv >> 12, pc - addr))
        fa_, fb_ = rec[164:168].hex(), rec[416:420].hex()
        fpsr, fpiar = struct.unpack('>II', rec[380:388])
        d = struct.unpack('>8I', rec[132:164])
        return '%s | A %s B %s | fpsr %08x iar%+d | d2 %08x d5 %08x d6 %08x | fp0 %s' % (
            ' '.join(ex) or '-', fa_, fb_, fpsr, fpiar - addr if fpiar else 0, d[2], d[5], d[6], rec[388:400].hex())
    for i in range(len(A) // REC_PROBE):
        ra = A[i * REC_PROBE:(i + 1) * REC_PROBE]
        line = '%3d %-44s %s' % (i, names[i] if i < len(names) else '?', show(ra))
        if Bb and len(Bb) >= (i + 1) * REC_PROBE:
            rb = Bb[i * REC_PROBE:(i + 1) * REC_PROBE]
            sb = show(rb)
            line += '\n    %-44s %s' % ('' if sb != show(ra) else '(same)', sb if sb != show(ra) else '')
        print(line)


if __name__ == '__main__':
    if sys.argv[1] == 'build':
        build(sys.argv[2])
    elif sys.argv[1] == 'compare':
        compare(sys.argv[2], sys.argv[3], sys.argv[4])
    elif sys.argv[1] == 'probes':
        probes(sys.argv[2], sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else None)
