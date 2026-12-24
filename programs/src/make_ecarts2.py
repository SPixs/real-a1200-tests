"""make_ecarts2.py OUT.asm: Chrono-Ecarts 2, what the first one left open (24 December 2026). The program is make_ecarts.py's, with other loops:
A what the 68020 does beside a write to the chip memory; B an operand read, changed and written back; C calls and returns by
the places of the call and of the routine; D branches taken by their place and their target's; E multiplications and
divisions by their operands; F shifts, bits and the rest of the integer unit; G code without the instruction cache.
    python3 make_ecarts2.py ecarts2.asm && vasmm68k_mot -Fhunkexe -m68020 -m68882 -no-opt -nosym -o ChronoEcarts2 ecarts2.asm
A name's « +a » is where the loop (or the branch) starts past a multiple of 4, « >b » its target."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
T = []  # as make_ecarts.py's: name, memory, flags, turns, prologue, body, epilogue, align


def t(name, body, mem=0, turns=1024, pro="", end="dbf d6,.l", align=0, flags=0):
    assert len(name) <= 30, name
    assert name not in [x[0] for x in T], name
    T.append((name, mem, flags, turns, pro, body, end, align))


def rep(n, body):
    return "rept %d\n%s\nendr" % (n, body)


def add(k, what="addq.l #1,d1"):
    return "\nrept %d\n%s\nendr" % (k, what) if k else ""


# A. writes to the chip memory
W = "move.l d0,(a0)"
for k in (1, 3, 5, 7, 9):
    t("ecrit (a0) + %d addq" % k, rep(8, W + add(k)), 2)
for k in (0, 1, 2, 4):
    t("ecrit 4(a0) + %d addq" % k, rep(8, "move.l d0,4(a0)" + add(k)), 2)
    t("ecrit (a0)+ + %d addq" % k, rep(8, "move.l d0,(a0)+" + add(k)) + "\nlea -32(a0),a0", 2)
    t("ecrit -(a0) + %d addq" % k, rep(8, "move.l d0,-(a0)" + add(k)) + "\nlea 32(a0),a0", 2, pro="lea 64(a0),a0")
    t("lit (a0)+ + %d addq" % k, rep(8, "move.l (a0)+,d0" + add(k)) + "\nlea -32(a0),a0", 2)
t("ecrit .w -(a0)", rep(8, "move.w d0,-(a0)") + "\nlea 16(a0),a0", 2, pro="lea 64(a0),a0")
t("lit -(a0)", rep(8, "move.l -(a0),d0") + "\nlea 32(a0),a0", 2, pro="lea 64(a0),a0")
for k in (2, 3):
    t("ecrit + %d nop" % k, rep(8, W + add(k, "nop")), 2)
t("ecrit nop addq", rep(8, W + "\nnop\naddq.l #1,d1"), 2)
t("ecrit addq nop", rep(8, W + "\naddq.l #1,d1\nnop"), 2)
t("ecrit mulu.w", rep(8, W + "\nmulu.w d1,d3"), 2)
t("ecrit lsl.l d1", rep(8, W + "\nlsl.l d1,d3"), 2)
t("ecrit lea 4(a0)", rep(8, W + "\nlea 4(a0),a1"), 2)
for k in (1, 2, 4, 6):
    t("ecrit %d addq lit" % k, rep(8, W + add(k) + "\nmove.l 4(a0),d3"), 2)
for k in (0, 1, 2, 4):
    t("copie (a0)+,(a1)+ + %d addq" % k, rep(8, "move.l (a0)+,(a1)+" + add(k)) + "\nlea -32(a0),a0\nlea -32(a1),a1", 2,
      pro="lea 256(a0),a1")
t("copie .w (a0)+,(a1)+", rep(8, "move.w (a0)+,(a1)+") + "\nlea -16(a0),a0\nlea -16(a1),a1", 2, pro="lea 256(a0),a1")
t("copie (a0),4(a1)", rep(8, "move.l (a0),4(a1)"), 2, pro="lea 256(a0),a1")
for k in (4, 8, 12):
    t("movem ecrit 4 + %d addq" % k, rep(4, "movem.l d0-d3,(a0)" + add(k)), 2)
t("movem ecrit 4 -(a0)", rep(4, "movem.l d0-d3,-(a0)") + "\nlea 64(a0),a0", 2, pro="lea 128(a0),a0")
t("movem.w ecrit 8", rep(2, "movem.w d0-d4/d7/a1/a2,(a0)"), 2)
t("movem.w lit 8", rep(2, "movem.w (a0),d0-d4/d7/a1/a2"), 2)
t("movem ecrit 1", rep(8, "movem.l d0,(a0)"), 2)
t("movem lit 1", rep(8, "movem.l (a0),d0"), 2)
t("ecrit immediat", rep(8, "move.l #$12345678,(a0)"), 2)

# B. read, changed, written back
for i in ("addq.l #1,(a0)", "add.l d0,(a0)", "andi.l #-1,(a0)", "clr.l (a0)"):
    for k in (1, 2, 4):
        t("%s + %d addq" % (i, k), rep(8, i + add(k)), 2)
for i in ("not.l (a0)", "bset #3,(a0)", "btst #3,(a0)", "asl.w (a0)", "tas (a0)", "st (a0)", "cmpi.l #1,(a0)", "tst.l (a0)", "add.l (a0),d3",
          "cmp.l (a0),d3", "addq.w #1,(a0)", "eori.b #1,(a0)"):
    t("8 " + i, rep(8, i), 2)

# C. calls and returns: four a turn, each at 4n + a, the routine at 4n + b
P = {0: "", 2: "    nop\n"}
for call, name in (("bsr.s .r\nnop", "bsr.s"), ("bsr.w .r", "bsr.w"), ("jsr (a2)\nnop", "jsr (a2)"), ("jsr (.r,pc)", "jsr pc")):
    for a in (0, 2):
        for b in (0, 2):
            t("4 %s +%d >%d" % (name, a, b), rep(4, call), align=a, pro="lea .r(pc),a2" if "a2" in call else "",
              end="dbf d6,.l\nrts\ncnop 0,4\n" + P[b] + ".r:")
t("4 bsr.s addq rts", rep(4, "bsr.s .r\nnop"), end="dbf d6,.l\nrts\ncnop 0,4\n.r: addq.l #1,d1")
t("4 bsr.s 3 addq rts", rep(4, "bsr.s .r\nnop"), end="dbf d6,.l\nrts\ncnop 0,4\n.r: addq.l #1,d1\naddq.l #1,d1\naddq.l #1,d1")
t("4 bsr.s rts 4 addq", rep(4, "bsr.s .r\nnop" + add(4)), end="dbf d6,.l\nrts\ncnop 0,4\n.r:")
t("4 pea rts", "\n".join("pea .p%d(pc)\nrts\n.p%d:" % (i, i) for i in range(4)))
t("4 jmp (a1)", "\n".join("lea .p%d(pc),a1\njmp (a1)\nnop\n.p%d:" % (i, i) for i in range(4)))
t("8 move.l d0,-(sp) (sp)+,d0", rep(8, "move.l d0,-(sp)\nmove.l (sp)+,d0"))
t("4 movem 4 -(sp) (sp)+", rep(4, "movem.l d0-d3,-(sp)\nmovem.l (sp)+,d0-d3"))
t("4 link unlk", rep(4, "link a1,#-8\nunlk a1"))

# D. branches taken, eight a turn, each at 4n + a, its target at 4n + b (units of 8 bytes, or 12)
def unit(kind, a, b, i):
    op = {"bra.s": "bra.s", "bra.w": "bra.w", "bne.s": "bne.s", "bne.w": "bne.w", "dbf": "dbf d7,", "jmp": "jmp"}[kind]
    long = 1 if kind in ("bra.w", "bne.w", "dbf", "jmp") else 0
    to = ".b%d" % i if kind != "jmp" else "(.b%d,pc)" % i
    size, at = 2 * (4 if not long else 6), a + 2 + 2 * long
    target = at + 2 if (at + 2) % 4 == b else at + 4
    pad, rest = (target - at) // 2, (a + size - target) // 2
    return "%s%s\n%s.b%d:\n%s" % (op if op[-1] == "," else op + " ", to, "nop\n" * pad, i, "nop\n" * rest)


for flags, off in ((0, ""), (1, "off ")):
    for kind in ("bra.s", "bra.w", "bne.s", "bne.w", "dbf", "jmp") if not flags else ("bra.s", "bne.w", "dbf"):
        for a in (0, 2):
            for b in (0, 2):
                t("%s8 %s +%d >%d" % (off, kind, a, b), "moveq #1,d0\nmoveq #-1,d7\nmoveq #1,d0\n" + ("nop\n" if not a else "") +
                  "".join(unit(kind, a, b, i) for i in range(8)), align=a if a else 0, flags=flags)
for a in (0, 2):
    for n in (3, 4, 5):
        t("%d nop dbf +%d" % (n, a), "nop\n" * n, turns=4096, align=a)
    for n in (2, 3):
        t("%d nop subq bne.s +%d" % (n, a), "nop\n" * n, turns=4096, end="subq.w #1,d6\nbne.s .l", align=a)
    t("lsl.l d1 dbf +%d" % a, "lsl.l d1,d0", turns=4096, align=a)
    t("lsl.l d1 subq bne.s +%d" % a, "lsl.l d1,d0", turns=4096, end="subq.w #1,d6\nbne.s .l", align=a)
    t("move.l (a0) dbf +%d" % a, "move.l (a0),d0", 2, turns=4096, align=a)
    t("move.l d0,(a0) dbf +%d" % a, "move.l d0,(a0)", 2, turns=4096, align=a)
    t("copie dbf +%d" % a, "move.l (a0)+,(a1)+", 2, turns=2048, align=a, pro="lea 16384(a0),a1")
    t("tst.b (a0) beq.s +%d" % a, "tst.b (a0)\nbeq.s .x\nnop\n.x:", 2, turns=2048, align=a, pro="clr.l (a0)")

# E. multiplications and divisions by their operands
def two(a, b):
    return "move.l #%s,d1\nmove.l #%s,d2" % (a, b)


for name, op in (("divs.w", "divs.w d1,d0"), ("divs.l", "divs.l d1,d0")):
    for s, a, b in (("-/+", "$7531", "-$1234567"), ("+/-", "-$7531", "$1234567"), ("-/-", "-$7531", "-$1234567"), ("1", "1", "7")):
        t("8 %s %s" % (name, s), rep(8, "move.l d2,d0\n" + op), pro=two(a, b))
t("8 divs.w trop grand", rep(8, "move.l d2,d0\ndivs.w d1,d0"), pro=two("3", "$12345678"))
t("8 divu.w 7/1", rep(8, "move.l d2,d0\ndivu.w d1,d0"), pro=two("1", "7"))
t("8 divu.w trop grand", rep(8, "move.l d2,d0\ndivu.w d1,d0"), pro=two("3", "$12345678"))
t("8 divu.l 7/1", rep(8, "move.l d2,d0\ndivu.l d1,d0"), pro=two("1", "7"))
t("8 divu.l 64 bits", rep(8, "moveq #1,d3\nmove.l d2,d0\ndivu.l d1,d3:d0"), pro=two("$7531", "$12345678"))
t("8 divs.l 64 bits", rep(8, "moveq #1,d3\nmove.l d2,d0\ndivs.l d1,d3:d0"), pro=two("$7531", "$12345678"))
for name in ("mulu.w", "muls.w", "mulu.l", "muls.l"):
    for s, a, b in (("0", "0", "0"), ("-1", "-1", "-1"), ("$5555", "$5555", "$5555")):
        t("8 %s par %s" % (name, s), rep(8, "move.l d2,d0\n%s d1,d0" % name), pro=two(a, b))
t("8 mulu.l 64 bits", rep(8, "move.l d2,d0\nmulu.l d1,d3:d0"), pro=two("$7531", "$12345678"))
t("8 mulu.w #,d0", rep(8, "mulu.w #$5555,d0"))

# F. the rest of the integer unit, 16 times
pro = "move.l #$7531,d1\nmove.l #$12345678,d2\nmove.l d2,d0"
for i in ("asl.l #8,d0", "asr.l #8,d0", "rol.l #8,d0", "ror.l #1,d0", "roxl.l #2,d0", "roxl.l #8,d0", "roxr.l #1,d0", "asl.w #1,d0", "asl.b #1,d0",
          "bchg #3,d0", "bclr #3,d0", "bset d1,d0", "bclr d1,d0", "btst d1,d0", "ext.w d0", "extb.l d0", "neg.l d0", "negx.l d0", "subx.l d1,d0",
          "abcd d1,d0", "sbcd d1,d0", "nbcd d0", "tas d0", "addq.w #1,a1", "adda.w d1,a1", "adda.l d1,a1", "suba.l d1,a1", "cmpa.l d1,a1",
          "cmpi.l #1,d0", "cmpi.w #1,d0", "addi.w #1,d0", "andi.b #1,d0", "move.w #1,d0", "move.l #1,d0", "movea.l d1,a1", "movea.w d1,a1",
          "lea (a0),a1", "lea 4(a0,d1.w),a1", "lea $1000.w,a1", "move.w ccr,d3", "move.w d3,ccr", "bftst d0{4:8}", "bfffo d0{4:8},d3", "bfset d0{4:8}",
          "pack d0,d3,#0", "unpk d0,d3,#0", "move.l usp,a1", "moveq #1,d0\nadd.l d1,d0", "chk.w d1,d3", "trapf", "cmpm.b (a0)+,(a0)+"):
    if i.startswith("move.l usp") or i.startswith("cmpm"):
        continue    # a privileged one, a memory's
    t("16 " + i.replace("\n", " ; "), rep(16, i), pro=pro + "\nmoveq #1,d3")
for n in (1, 8, 31):
    t("16 asr.l d1,d0 de %d" % n, rep(16, "asr.l d1,d0"), pro="moveq #%d,d1" % n)
    t("16 ror.l d1,d0 de %d" % n, rep(16, "ror.l d1,d0"), pro="moveq #%d,d1" % n)
    t("16 roxl.l d1,d0 de %d" % n, rep(16, "roxl.l d1,d0"), pro="moveq #%d,d1" % n)
t("16 lsr.l d1,d0 de 8", rep(16, "lsr.l d1,d0"), pro="moveq #8,d1")
t("16 roxr.l d1,d0 de 8", rep(16, "roxr.l d1,d0"), pro="moveq #8,d1")

# G. without the instruction cache
off = lambda name, body, **k: t("off " + name, body, flags=1, **k)
for a in (0, 2):
    for n in range(5):
        off("%d nop dbf +%d" % (n, a), "nop\n" * n, turns=2048, align=a)
    for n in (0, 1, 2):
        off("%d nop subq bne.s +%d" % (n, a), "nop\n" * n, turns=2048, end="subq.w #1,d6\nbne.s .l", align=a)
    off("lsl.l d1 dbf +%d" % a, "lsl.l d1,d0", turns=2048, align=a)
    off("rol.l d1 dbf +%d" % a, "rol.l d1,d0", turns=2048, align=a)
    off("mulu.w dbf +%d" % a, "mulu.w d1,d0", turns=2048, align=a)
    off("lsl.l bra.s mulu.w +%d" % a, "lsl.l d1,d0\nbra.s .x\nnop\n.x: mulu.w d1,d0", turns=2048, align=a)
    off("addq bra.s addq +%d" % a, "addq.l #1,d0\nbra.s .x\nnop\n.x: addq.l #1,d0", turns=2048, align=a)
    off("move.l (a0),d0 dbf +%d" % a, "move.l (a0),d0", mem=2, turns=2048, align=a)
    off("move.l d0,(a0) dbf +%d" % a, "move.l d0,(a0)", mem=2, turns=2048, align=a)
    off("2 move.l (a0),d0 dbf +%d" % a, rep(2, "move.l (a0),d0"), mem=2, turns=2048, align=a)
    off("copie dbf +%d" % a, "move.l (a0)+,(a1)+", mem=2, turns=2048, align=a, pro="lea 16384(a0),a1")
    off("andi.w (a0) subq bne.s +%d" % a, "andi.w #15,(a0)", mem=2, turns=2048, end="subq.w #1,d6\nbne.s .l", align=a)
    off("8 beq.s non pris +%d" % a, "moveq #1,d0\n" + rep(8, "beq.s .z") + "\nnop\n.z:", align=a)
    off("4 beq.w non pris +%d" % a, "moveq #1,d0\n" + rep(4, "beq.w .z") + "\nnop\n.z:", align=a)
    for b in (0, 2):
        off("4 bsr.s rts +%d >%d" % (a, b), rep(4, "bsr.s .r\nnop"), align=a, end="dbf d6,.l\nrts\ncnop 0,4\n" + P[b] + ".r:")
for i in ("nop", "addq.l #1,d0", "lsl.l #1,d0", "lsl.l d1,d0", "rol.l d1,d0", "add.l #1,d0", "move.w #1,d0", "lea 4(a0),a1", "exg d0,d1", "mulu.w d1,d0"):
    off("32 " + i, rep(32, i), turns=256, pro="moveq #1,d1")
for i in ("move.l (a0),d0", "move.l d0,(a0)", "move.l 4(a0),d0", "move.l #1,(a0)", "addq.l #1,(a0)", "tst.w (a0)", "clr.l (a0)", "move.l (a0),(a1)"):
    off("16 " + i, rep(16, i), mem=2, turns=256, pro="lea 256(a0),a1")
off("16 move.l (a0),d0 nop", rep(16, "move.l (a0),d0\nnop"), mem=2, turns=256)
off("16 move.l d0,(a0) nop", rep(16, "move.l d0,(a0)\nnop"), mem=2, turns=256)
off("movem ecrit 8", rep(4, "movem.l d0-d4/d7/a1/a2,(a0)"), mem=2, turns=512)
off("movem lit 8", rep(4, "movem.l (a0),d0-d4/d7/a1/a2"), mem=2, turns=512)

if __name__ == "__main__":
    # the rest of the program is make_ecarts.py's, from its first line after its own table
    gen = open(os.path.join(HERE, "make_ecarts.py")).read()
    tail = gen[gen.index('a, b = src.index("; The tests'):]
    src = open(os.path.join(HERE, "fastram.asm")).read()
    tail = re.sub(r'"Chrono-Ecarts 1 \(Labo A1200\)"', '"Chrono-Ecarts 2 (Labo A1200)"', tail)
    tail = tail.replace("ecarts.asm: Chrono-Ecarts, written by make_ecarts.py", "ecarts2.asm: Chrono-Ecarts 2, written by make_ecarts2.py")
    exec(compile(tail, "make_ecarts.py", "exec"))
