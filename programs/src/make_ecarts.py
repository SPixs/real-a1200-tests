"""make_ecarts.py OUT.asm: Chrono-Ecarts, where an emulator's 68020 and buses part from a real A1200 (24 December
2026), generated from fastram.asm: the same clock (ReadEClock, seven runs, the least and the most, the
display's DMA off), other loops. Each is timed alone: a branch by its place, an instruction 16 times, an access to a memory
followed by 0, 2, 4... ADDQ (what the 68020 does while the access is still under way), accesses in a row.
    python3 make_ecarts.py ecarts.asm && vasmm68k_mot -Fhunkexe -m68020 -m68882 -no-opt -nosym -o ChronoEcarts ecarts.asm
    ChronoEcarts >Resultats/chrono-ecarts.txt
A line: the test, its turns, the least and the most ticks. Clocks a turn: ticks x (CPU clock / 709,379) / turns."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "fastram.asm")).read()
T = []  # name, memory (0 none, 1 Fast, 2 chip, 3 ROM, 4 code in Fast, 5 code in chip), flags, turns, prologue, body, epilogue


def t(name, body, mem=0, turns=1024, pro="", end="dbf d6,.l", align=0, flags=0):
    assert len(name) <= 30, name
    T.append((name, mem, flags, turns, pro, body, end, align))


# the branches, the loop's first instruction on a multiple of 4 or 2 past it
for a in (0, 2):
    s = " +%d" % a
    t("dbf" + s, "", turns=16384, align=a)
    t("nop dbf" + s, "nop", turns=8192, align=a)
    t("nop nop dbf" + s, "nop\nnop", turns=8192, align=a)
    t("subq bne.s" + s, "", turns=8192, end="subq.w #1,d6\nbne.s .l", align=a)
    t("addq subq bne.s" + s, "addq.l #1,d1", turns=8192, end="subq.w #1,d6\nbne.s .l", align=a)
    t("2 addq subq bne.s" + s, "addq.l #1,d1\naddq.l #1,d2", turns=8192, end="subq.w #1,d6\nbne.s .l", align=a)
    t("subq bne.w" + s, "", turns=8192, end="subq.w #1,d6\nbne.w .l", align=a)
    t("8 bra.s" + s, "rept 8\nbra.s *+4\nnop\nendr", align=a, turns=2048)
    t("8 bra.w" + s, "rept 8\nbra.w *+6\nnop\nendr", align=a, turns=2048)
    t("16 beq.s non pris" + s, "moveq #1,d0\nrept 16\nbeq.s .z\nendr\nnop\n.z:", align=a)
    t("8 beq.w non pris" + s, "moveq #1,d0\nrept 8\nbeq.w .z\nendr\nnop\n.z:", align=a)
    t("8 bsr.s rts" + s, "rept 8\nbsr.s .r\nendr", align=a, end="dbf d6,.l\nrts\n.r:")
    t("8 jsr (a2) rts" + s, "rept 8\njsr (a2)\nendr", align=a, pro="lea .r(pc),a2", end="dbf d6,.l\nrts\n.r:")

# an instruction 16 times
pro = "move.l #$7531,d1\nmove.l #$12345678,d2\nmove.l d2,d0"
for i in ("moveq #0,d0", "nop", "addq.l #1,d0", "add.l d1,d0", "add.l #$1234567,d0", "cmp.l d1,d0", "and.l d1,d0", "move.l d1,d0",
          "move.l a0,d0", "clr.l d0", "tst.l d0", "not.l d0", "swap d0", "ext.l d0", "exg d0,d1", "sne d0", "btst #3,d0", "bset #3,d0",
          "lsl.l #1,d0", "lsl.l #8,d0", "lsr.l #4,d0", "asl.l #1,d0", "asr.l #1,d0", "rol.l #1,d0", "ror.l #8,d0", "roxl.l #1,d0",
          "lea 4(a0),a1", "lea (a0,d1.l*4),a1", "addx.l d1,d0", "bfextu d0{4:8},d3", "bfins d1,d0{4:8}", "mulu.w d1,d0", "muls.l d1,d0"):
    t("16 " + i, "rept 16\n" + i + "\nendr", pro=pro)
for n in (1, 4, 16, 31):
    t("16 lsl.l d1,d0 de %d" % n, "rept 16\nlsl.l d1,d0\nendr", pro="moveq #%d,d1" % n)
    t("16 asl.l d1,d0 de %d" % n, "rept 16\nasl.l d1,d0\nendr", pro="moveq #%d,d1" % n)
    t("16 rol.l d1,d0 de %d" % n, "rept 16\nrol.l d1,d0\nendr", pro="moveq #%d,d1" % n)
for i in ("divu.w d1,d0", "divs.w d1,d0", "divu.l d1,d0", "divs.l d1,d0"):
    t("8 move.l " + i, "rept 8\nmove.l d2,d0\n" + i + "\nendr", pro=pro)

# the memories: accesses in a row, then each followed by integer work
for mem, m, most in ((2, "chip", 14), (3, "ROM", 8), (1, "fast", 8)):
    for s in "lwb":
        t("%s 16 lit .%s" % (m, s), "rept 16\nmove.%s (a0),d0\nendr" % s, mem)
        if mem != 3:
            t("%s 16 ecrit .%s" % (m, s), "rept 16\nmove.%s d0,(a0)\nendr" % s, mem)
    t(m + " 2 movem lit 8", "rept 2\nmovem.l (a0),d0-d4/d7/a1/a2\nendr", mem)
    for k in range(0, most + 1, 2):
        t("%s 8 lit + %d addq" % (m, k), "rept 8\nmove.l (a0),d0\nrept %d\naddq.l #1,d1\nendr\nendr" % k, mem)
        if mem != 3:
            t("%s 8 ecrit + %d addq" % (m, k), "rept 8\nmove.l d0,(a0)\nrept %d\naddq.l #1,d1\nendr\nendr" % k, mem)
    if mem != 3:
        t(m + " 2 movem ecrit 8", "rept 2\nmovem.l d0-d4/d7/a1/a2,(a0)\nendr", mem)
        t(m + " 8 ecrit lit", "rept 8\nmove.l d0,(a0)\nmove.l 4(a0),d1\nendr", mem)
        t(m + " 8 ecrit nop", "rept 8\nmove.l d0,(a0)\nnop\nendr", mem)
        t(m + " 16 clr.l", "rept 16\nclr.l (a0)\nendr", mem)
        t(m + " 8 add.l d0,(a0)", "rept 8\nadd.l d0,(a0)\nendr", mem)
        for n in (1, 2, 3, 4):
            t("%s %d ecrit 24 addq" % (m, n), "rept %d\nmove.l d0,(a0)\nendr\nrept 24\naddq.l #1,d1\nendr" % n, mem)
c = "lea $dff000,a1"
t("16 COLOR00 ecrit", "rept 16\nmove.w d0,$180(a1)\nendr", pro=c + "\nmove.w #0,d0")
for k in (0, 4, 8):
    t("8 COLOR00 ecrit + %d addq" % k, "rept 8\nmove.w d0,$180(a1)\nrept %d\naddq.l #1,d1\nendr\nendr" % k, pro=c + "\nmove.w #0,d0")
t("16 VHPOSR lu", "rept 16\nmove.w $006(a1),d0\nendr", pro=c)
# code longer than the cache (192 MOVEQ), from each memory, the cache on and off
for mem, m in ((4, "fast"), (5, "chip")):
    for f, n in ((0, "avec"), (1, "sans")):
        t("code %s 192 moveq %s cache" % (m, n), None, mem, 256, flags=f)

a, b = src.index("; The tests' routines"), src.index("; The code-fetch routine")
rout, tab, names = [], [], []
for k, (name, mem, flags, turns, pro, body, end, align) in enumerate(T):
    ind = lambda x: "".join((l if l.endswith(":") else "    " + l) + "\n" for l in x.split("\n") if l)
    if body is not None:
        rout.append("e_%d:\n%s    bra.w .g\n    cnop 0,4\n%s.g:\n.l:\n%s%s    rts\n" % (k, ind(pro), "    nop\n" * (align // 2), ind(body), ind(end)))
    tab.append("    T %s,m_%d,%d,1,%d,%d,0\n" % ("e_%d" % k if body is not None else "code_begin", k, turns, mem, flags))
    names.append("m_%d: dc.b '%s',0\n" % (k, name))
s = src[:a] + "".join(rout) + "\n" + src[b:]
s = s.replace(".l: rept 64\n    moveq #0,d0\n    endr\n    dbf d6,.l\n    rts\ncode_end:", ".l: rept 192\n    moveq #0,d0\n    endr\n    dbf d6,.l\n    rts\ncode_end:")
s = s.replace("    sub.l #$100,d0\n", "    sub.l #$400,d0\n")
i = s.index("\ntests:\n") + len("\ntests:\n")
j = s.index("dosname:    dc.b")
s = s[:i] + "".join(tab) + "    dc.l 0\n" + "".join(names) + s[j:]
s = s.replace("Chrono-Acces 1 (Labo A1200)", "Chrono-Ecarts 1 (Labo A1200)").replace("test                            acces   tics min   max", "essai                           tours   tics min   max")
s = s.replace("results:    ds.l 2*64", "results:    ds.l 2*%d" % (len(T) + 4))
s = "; ecarts.asm: Chrono-Ecarts, written by make_ecarts.py from fastram.asm: not to be changed by hand.\n" + s[s.index("\n    section code,code"):]
open(sys.argv[1], "w").write(s)
print(len(T), "tests")
