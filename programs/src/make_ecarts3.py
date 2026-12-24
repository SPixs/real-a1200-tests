"""make_ecarts3.py OUT.asm: Chrono-Ecarts 3, the last questions to an A1200 without its Blizzard (24 December 2026). The program is make_ecarts.py's, with other loops and two more ways to run them:
H 240 loops drawn at random from a fixed seed, in the cache, without it, and under six planes: half of them stay unread
until BAE is settled; I every addressing mode, read from the Kickstart, whose bus does not wait for the chips; J longs and
words at odd addresses; K TRAP and RTE, BKPT's kin; L what is left of the integer unit; M routines of the Kickstart.
    python3 make_ecarts3.py ecarts3.asm && vasmm68k_mot -Fhunkexe -m68020 -m68882 -no-opt -nosym -o ChronoEcarts3 ecarts3.asm
N the same small loops beside the displays an A1200's games have, and beside a blit; O MOVEM by its registers.
The tests are in blocks, each written to the file as soon as it is done, and the whole is run twice.
Flags: 1 the instruction cache off; 4 a display on, each run started on line $50: bits 4 to 6 which one (0 six planes of
low resolution, 1 eight, 2 eight by 64 bits (FMODE 3), 3 four of high resolution, 4 the same by 64 bits); 8 a blit started
just before each run (bit 7: a clear, else a copy), waited for after it."""
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
T = []


def t(name, body, mem=0, turns=1024, pro="", end="dbf d6,.l", align=0, flags=0):
    assert len(name) <= 30, name
    assert name not in [x[0] for x in T], name
    T.append((name, mem, flags, turns, pro, body, end, align))


def rep(n, body):
    return "rept %d\n%s\nendr" % (n, body)


# H. loops at random. d0-d3 data, d4 a loop's constant, a0 the memory (reset at each turn), a1 a second place.
def loop(rnd):
    simple = ["moveq #5,d0", "addq.l #1,d1", "add.l d4,d2", "sub.w d1,d3", "and.l d4,d0", "move.l d1,d2", "move.w d2,d3", "cmp.l d1,d2", "tst.l d3",
              "swap d2", "ext.l d3", "not.l d1", "neg.w d2", "lsl.l #3,d1", "lsr.w #1,d2", "asl.l #1,d3", "asr.l #2,d1", "rol.l #4,d2",
              "lsr.l d4,d1", "asl.w d4,d2", "roxl.l #1,d3", "bset #4,d1", "btst #2,d2", "btst d4,d1", "exg d1,d2", "addx.l d1,d2", "mulu.w d4,d3",
              "lea 8(a0),a1", "adda.w d4,a1", "addi.l #$12345,d2", "cmpi.w #7,d1", "seq d3", "nop", "bfextu d1{3:7},d2", "move.l #$1000,d3"]
    memory = ["move.l (a0),d1", "move.w 6(a0),d2", "move.b 3(a0),d3", "move.l (a1)+,d0", "add.l 4(a0),d1", "cmp.w (a0),d2", "tst.w 2(a0)", "move.l d1,(a0)",
              "move.w d2,8(a0)", "move.l d3,(a1)+", "move.b d1,(a0)", "clr.w 4(a0)", "addq.w #1,(a0)", "or.l d1,4(a0)", "move.l (a0),12(a0)",
              "move.l d2,-(sp)\nmove.l (sp)+,d3", "movem.l d1-d3,16(a0)", "movem.l 16(a0),d1-d3", "move.l 4(a0,d4.l),d1", "bset #1,(a0)", "move.l #7,(a0)"]
    out, n, jumps = [], rnd.randint(2, 9), 0
    for _ in range(n):
        r = rnd.random()
        if r < .5:
            out.append(rnd.choice(simple))
        elif r < .82:
            out.append(rnd.choice(memory))
        elif r < .94:
            jumps += 1
            skipped = "\n".join(rnd.choice(simple) for _ in range(rnd.randint(1, 2)))
            cond = rnd.choice(["bra.s", "bne.s", "beq.s", "bra.w", "bpl.s", "bcs.w"])
            out.append("%s .j%d\n%s\n.j%d:" % (cond, jumps, skipped, jumps))
        else:
            out.append(rnd.choice(["bsr.s .sub", "bsr.w .sub", "jsr (.sub,pc)"]))
    return "lea 64(a0),a1\n" + "\n".join(out)


rnd = random.Random(19850723)
for kind, flags, n in (("cache", 0, 80), ("off", 1, 80), ("plans", 4, 40), ("plans off", 5, 40)):
    for i in range(n):
        end = rnd.choice(["dbf d6,.l", "subq.w #1,d6\nbne.s .l"]) + "\nrts\ncnop 0,4\n" + rnd.choice(["", "nop\n"]) + ".sub: " + rnd.choice(["", "addq.l #1,d1\n"])
        t("%s hasard %02d" % (kind, i), loop(rnd), 2, turns={0: 512, 1: 512, 4: 96, 5: 64}[flags], align=rnd.choice([0, 2]), flags=flags,
          pro="moveq #31,d0\n.c: clr.l (a0)+\ndbf d0,.c\nlea -128(a0),a0\nmoveq #0,d0\nadd.l d0,d0\nmoveq #1,d0\nmoveq #2,d1\nmoveq #3,d2\n"
          "moveq #4,d3\nmoveq #3,d4", end=end)

# I. the addressing modes, from the Kickstart (no wait for the chips' bus)
EA = ["(a0)", "(a0)+", "-(a0)", "4(a0)", "4(a0,d1.w)", "4(a0,d1.l*4)", "(a0,d1.w*2)", "($1000,a0)", "($1000,a0,d1.w)", "$f80004", "([4,a1])", "([4,a1],d1.w,4)", "([4,a1,d1.w])"]
P = "moveq #4,d1\nlea ptrs,a1\nlea 256(a0),a0\nmove.l a0,4(a1)\nmove.l a0,8(a1)"
for e in EA:
    back = {"(a0)+": "\nlea -32(a0),a0", "-(a0)": "\nlea 32(a0),a0"}.get(e, "")
    t("rom move.l %s,d0" % e, rep(8, "move.l %s,d0" % e) + back, 3, pro=P)
for e in ("(a0)", "4(a0)", "4(a0,d1.w)", "$f80004"):
    t("rom move.w %s,d0" % e, rep(8, "move.w %s,d0" % e), 3, pro=P)
    t("rom add.l %s,d0" % e, rep(8, "add.l %s,d0" % e), 3, pro=P)
    t("rom move.l %s,a2" % e, rep(8, "move.l %s,a2" % e), 3, pro=P)
for i in ("tst.l (a0)", "cmp.l (a0),d0", "cmpi.l #1,(a0)", "cmpi.w #1,(a0)", "btst #1,(a0)", "btst d1,(a0)", "adda.w (a0),a2", "adda.l (a0),a2", "cmpa.w (a0),a2",
          "cmpa.l (a0),a2", "mulu.w (a0),d0", "divu.w (a0),d3", "bftst (a0){3:7}", "bfextu (a0){3:7},d0", "bfextu (a0){28:12},d0", "chk.w (a0),d1", "move.w (a0),ccr",
          "movem.l (a0),d0", "movem.l (a0),d0-d3", "movem.w (a0),d0-d3", "movem.l 4(a0),d0-d3", "lea ([4,a1]),a2", "pea (a0)\naddq.l #4,sp",
          "move.l (a0),d0\naddq.l #1,d2", "move.l (a0),d0\naddq.l #1,d2\naddq.l #1,d2", "move.l (a0),d0\nnop", "move.l (a0),d0\nadd.l d0,d2",
          "move.l (a0),d0\nlsl.l #2,d2", "move.l (a0),d0\nmulu.w d1,d2", "tst.b (a0)\nbeq.s *+4\nnop", "move.b (a0)+,d0\nmove.b -(a0),d2"):
    name = i.replace("\naddq.l #4,sp", " pop").replace("tst.b (a0)\nbeq.s *+4\nnop", "tst.b (a0) beq.s").replace("move.l (a0),d0\n", "lit ").replace("\n", " ").replace("addq.l #1,d2", "addq").replace("move.b (a0)+,d0 move.b -(a0),d2", "move.b (a0)+ -(a0)")
    t("rom " + name, rep(8, i), 3, pro=P + "\nmoveq #9,d3")
t("rom dbf", "move.l (a0),d0", 3, turns=8192)
t("rom dbf +2", "move.l (a0),d0", 3, turns=8192, align=2)
t("rom bytes scan", "tst.b (a0)+", 3, turns=1024, end="dbf d6,.l")
for a in (0, 2):
    t("off rom move.l (a0),d0 +%d" % a, rep(8, "move.l (a0),d0"), 3, flags=1, align=a)
    t("off rom move.l 4(a0),d0 +%d" % a, rep(8, "move.l 4(a0),d0"), 3, flags=1, align=a)

# J. longs and words that are not on their multiple
for m, mem in (("rom", 3), ("chip", 2)):
    for s, o in (("l", 1), ("l", 2), ("l", 3), ("w", 1), ("w", 3)):
        t("%s lit .%s a +%d" % (m, s, o), rep(8, "move.%s %d(a0),d0" % (s, o)), mem)
        if mem == 2:
            t("chip ecrit .%s a +%d" % (s, o), rep(8, "move.%s d0,%d(a0)" % (s, o)), mem)
t("chip movem.l lit a +2", rep(2, "movem.l 2(a0),d0-d3"), 2)
t("chip movem.l ecrit a +2", rep(2, "movem.l d0-d3,2(a0)"), 2)

# K. exceptions, their vectors in the chip memory at 0 (the bare machine's VBR): TRAP #5's lent for the run
V = "move.l $94.w,oldvec\nlea .h(pc),a1\nmove.l a1,$94.w\nbra.s .v\ncnop 0,4\n.h: %srte\n.v:"
R = "dbf d6,.l\nmove.l oldvec,$94.w"
for name, h in (("trap rte", ""), ("trap addq rte", "addq.l #1,d1\n"), ("trap 3 addq rte", "addq.l #1,d1\naddq.l #1,d1\naddq.l #1,d1\n"),
                ("trap tst 2(sp) rte", "tst.l 2(sp)\n"), ("trap movem rte", "movem.l d0-d3,-(sp)\nmovem.l (sp)+,d0-d3\n")):
    for flags in (0, 1):
        t(("off " if flags else "") + name, rep(4, "trap #5"), turns=256, flags=flags, pro=V % h, end=R)

# L. the rest of the integer unit
pro = "move.l #$7531,d1\nmove.l #$12345678,d2\nmove.l d2,d0\nmoveq #1,d3"
for i in ("cmpa.w d1,a1", "suba.w d1,a1", "adda.w #4,a1", "bchg d1,d0", "eori.l #1,d0", "eor.l d1,d0", "or.l d1,d0", "sub.l d1,d0", "add.b d1,d0", "add.w d1,d0",
          "move.b d1,d0", "neg.w d0", "not.b d0", "clr.w d0", "tst.b d0", "subq.l #1,d0", "subq.w #1,a1", "roxr.l #2,d0", "roxl.w #1,d0", "asr.w #1,d0",
          "lsr.b #1,d0", "ror.w #1,d0", "rol.w #8,d0", "bfexts d0{4:8},d3", "bfchg d0{4:8}", "bfclr d0{4:8}", "bfins d1,d0{0:32}", "bfextu d0{d1:d3},d2",
          "cas.l d1,d2,(a1)", "move.w sr,d3", "andi #$ff,ccr", "ori #0,ccr", "trapv", "extb.l d1", "sgt d0", "dbf d0,*+4", "cmp2.l (a1),d1", "asl.l #4,d0", "asr.l #4,d0",
          "lea (4,a0,d1.w*2),a1", "move.l a1,a0", "exg a0,a1", "exg d0,a1", "movea.w #4,a1"):
    if i.startswith("move.w sr"):
        continue    # privileged on a 68020
    t("16 " + i, rep(16, i), pro=pro + ("\nlea ptrs,a1" if "(a1)" in i else "") + ("\nmoveq #-1,d0" if "dbf" in i else ""))
for s, a, b in (("x 0", "$7531", "0"), ("0 x", "0", "$7531"), ("1 x", "1", "$7531"), ("$ff x", "$ff", "$7531"), ("$ffff x", "$ffff", "$7531"), ("-1 -1", "-1", "-1"),
                ("$8000 x", "$8000", "$7531"), ("$aaaa x", "$aaaa", "$7531")):
    for op in ("mulu.w", "muls.w", "mulu.l"):
        t("8 %s %s" % (op, s), rep(8, "move.l d2,d0\n%s d1,d0" % op), pro="move.l #%s,d1\nmove.l #%s,d2" % (a, b))
for op, s, a, b in (("divu.w", "juste trop", "$7531", "$75310000"), ("divu.w", "juste assez", "$7531", "$7530ffff"), ("divs.w", "trop, tard", "$7531", "$40000000"),
                    ("divs.w", "-, trop grand", "-3", "$12345678"), ("divu.w", "0/x", "$7531", "0"), ("divs.w", "0/x", "$7531", "0"), ("divu.w", "x/$ffff", "$ffff", "$12345678")):
    t("8 %s %s" % (op, s), rep(8, "move.l d2,d0\n%s d1,d0" % op), pro="move.l #%s,d1\nmove.l #%s,d2" % (a, b))
for op in ("divu.l", "divs.l"):
    t("8 %s trop grand" % op, rep(8, "moveq #9,d3\nmove.l d2,d0\n%s d1,d3:d0" % op), pro="moveq #3,d1\nmove.l #$12345678,d2")
t("chip 8 CIA lu + 0 addq", rep(8, "tst.b $bfe001"), turns=256)
for k in (4, 8, 16):
    t("chip 8 CIA lu + %d addq" % k, rep(8, "tst.b $bfe001\nrept %d\naddq.l #1,d1\nendr" % k), turns=256)
for r in ("$dff002", "$dff006", "$dff01e", "$bfd000"):
    t("8 move.w %s" % r if r[1] == "d" else "8 tst.b %s" % r, rep(8, ("move.w %s,d0" if r[1] == "d" else "tst.b %s") % r), turns=512)
t("8 move.l $dff004,d0", rep(8, "move.l $dff004,d0"), turns=512)
t("8 move.l d0,$dff180", rep(8, "move.l d0,$dff180"), turns=512, pro="moveq #0,d0")

# M. the Kickstart's own routines, called whole, the cache on and off: exec's, by their offsets. One that SetPatch has
# replaced by its own in memory is left out: its row says a few ticks.
MEM = "move.l chipbuf,a0\n%slea 1024(a0),a1\nmove.l #%d,d0"
for flags, off in ((0, ""), (1, "off ")):
    for name, calls, set_ in (("CopyMem 256", (-624,), MEM % ("", 256)), ("CopyMem 255 impair", (-624,), MEM % ("addq.l #1,a0\n", 255)),
                              ("CopyMemQuick 256", (-630,), MEM % ("", 256)), ("FindTask 0", (-294,), "sub.l a1,a1"), ("Forbid Permit", (-132, -138), ""),
                              ("SetSignal", (-306,), "moveq #0,d0\nmoveq #0,d1"), ("TypeOfMem", (-534,), "move.l chipbuf,a1")):
        t("%sROM %s" % (off, name), "movem.l d6/a6,-(sp)\nmove.l 4.w,a6\n%s\n%s\nmovem.l (sp)+,d6/a6" % (set_, "\n".join("jsr %d(a6)" % c for c in calls)),
          turns=64, flags=flags, pro="move.l 4.w,a2\nmove.l %d(a2),d0\ncmp.l #$f80000,d0\nbhs.s .rom\nrts\n.rom:" % (calls[0] + 2))

# N. beside a display, beside a blit
SMALL = (("boucle", "addq.l #1,d1\nlsl.l d4,d2", 2), ("ecrit", rep(4, "move.l d0,(a0)"), 2), ("lit", rep(4, "move.l (a0),d0"), 2),
         ("ecrit 4 addq", rep(4, "move.l d0,(a0)\nrept 4\naddq.l #1,d1\nendr"), 2), ("copie", rep(4, "move.l (a0),64(a0)"), 2),
         ("movem", "movem.l (a0),d0-d3\nmovem.l d0-d3,64(a0)", 2), ("rom", rep(4, "move.l (a0),d0"), 3))
for kind, name in enumerate(("6 pl", "8 pl", "8 pl f3", "4 hi", "4 hi f3")):
    for off in (0, 1):
        for w, body, mem in SMALL:
            t("%s%s %s" % ("off " if off else "", name, w), body, mem, turns=128, flags=4 | kind << 4 | off, pro="moveq #3,d4\nmoveq #1,d2")
for kind, name in ((0, "copie"), (128, "efface")):
    for off in (0, 1):
        for w, body, mem in SMALL:
            t("%sblit %s %s" % ("off " if off else "", name, w), body, mem, turns=96, flags=8 | kind | off, pro="moveq #3,d4\nmoveq #1,d2")

# O. MOVEM by its registers
REGS = ["d0", "d1", "d2", "d3", "d4", "d7", "a1", "a2", "a5"]
for off in (0, 1):
    for n in (1, 2, 3, 5, 7, 9):
        r = "/".join(REGS[:n])
        for w, body, mem in (("lit", "movem.l (a0),%s" % r, 2), ("ecrit", "movem.l %s,(a0)" % r, 2), ("rom", "movem.l (a0),%s" % r, 3)):
            t("%smovem %s %d reg" % ("off " if off else "", w, n), rep(4, body), mem, turns=256, flags=off)

# Fewer turns for what lasts: no run longer than half a frame, for the system's vertical blank not to be in all seven
SHORT = {
    256: ["off hasard 18", "rom move.l ([4,a1]),d0", "rom move.l ([4,a1],d1.w,4),d0", "rom move.l ([4,a1,d1.w]),d0", "rom mulu.w (a0),d0",
        "rom divu.w (a0),d3", "rom movem.l 4(a0),d0-d3", "rom lit mulu.w d1,d2", "8 mulu.l x 0", "8 mulu.l 0 x", "8 mulu.l 1 x",
        "8 mulu.l $ff x", "8 mulu.l $ffff x", "8 mulu.l -1 -1", "8 mulu.l $8000 x", "8 mulu.l $aaaa x", "8 divu.w juste trop",
        "8 divu.w juste assez", "8 divs.w trop, tard", "8 divs.w -, trop grand", "8 divu.w 0/x", "8 divs.w 0/x", "8 divu.w x/$ffff",
        "8 tst.b $bfd000"],
    512: ["rom bfextu (a0){3:7},d0", "rom bfextu (a0){28:12},d0", "rom movem.l (a0),d0", "rom movem.l (a0),d0-d3", "rom movem.w (a0),d0-d3",
        "rom lea ([4,a1]),a2", "rom move.b (a0)+ -(a0)", "off rom move.l 4(a0),d0 +0", "rom lit .l a +1", "rom lit .l a +3",
        "chip lit .l a +1", "chip ecrit .l a +1", "chip lit .l a +2", "chip ecrit .l a +2", "chip lit .l a +3", "chip ecrit .l a +3",
        "chip lit .w a +1", "chip ecrit .w a +1", "chip lit .w a +3", "chip ecrit .w a +3", "chip movem.l lit a +2",
        "chip movem.l ecrit a +2", "16 roxr.l #2,d0", "16 ror.w #1,d0", "16 rol.w #8,d0", "16 bfexts d0{4:8},d3", "16 bfchg d0{4:8}",
        "16 bfclr d0{4:8}", "16 bfins d1,d0{0:32}", "16 bfextu d0{d1:d3},d2", "16 andi #$ff,ccr", "16 ori #0,ccr", "16 asl.l #4,d0",
        "8 mulu.w x 0", "8 muls.w x 0", "8 mulu.w 0 x", "8 muls.w 0 x", "8 mulu.w 1 x", "8 muls.w 1 x", "8 mulu.w $ff x",
        "8 muls.w $ff x", "8 mulu.w $ffff x", "8 muls.w $ffff x", "8 mulu.w -1 -1", "8 muls.w -1 -1", "8 mulu.w $8000 x",
        "8 muls.w $8000 x", "8 mulu.w $aaaa x", "8 muls.w $aaaa x"],
    128: ["off trap 3 addq rte", "off trap tst 2(sp) rte", "trap movem rte", "off trap movem rte", "16 cas.l d1,d2,(a1)",
        "16 cmp2.l (a1),d1", "8 divu.l trop grand", "8 divs.l trop grand", "chip 8 CIA lu + 16 addq"],
}
TURNS = {name: n for n, names in SHORT.items() for name in names}
T = [(x[0], x[1], x[2], TURNS.get(x[0], x[3])) + x[4:] for x in T]

if __name__ == "__main__":
    gen = open(os.path.join(HERE, "make_ecarts.py")).read()
    tail = gen[gen.index('a, b = src.index("; The tests'):]
    src = open(os.path.join(HERE, "fastram.asm")).read()

    def put(a, b):
        global src
        assert src.count(a) == 1, (src.count(a), a)
        src = src.replace(a, b)
    # a display for the tests that ask for one, each run started on the same line; a blit for others
    put(".rep:\n    tst.w hasfpu\n", """.rep:
    btst #3,15(a4)
    beq.w .noblit
    lea $dff000,a6
.bw0:
    btst #6,2(a6)
    bne.s .bw0
    move.l #$09f00000,d0        ; A copied to D, at the same place
    move.l chipbuf,d1
    add.l #$1000,d1
    btst #7,15(a4)
    beq.s .bcopy
    move.l #$01000000,d0        ; D cleared
    add.l #$8000,d1
.bcopy:
    move.l d0,$40(a6)
    move.l #-1,$44(a6)
    clr.l $64(a6)
    move.l d1,$50(a6)
    move.l d1,$54(a6)
    move.w #500*64+32,$58(a6)
.noblit:
    btst #2,15(a4)
    beq.w .noplanes
    lea $dff000,a6
    move.w 14(a4),d0
    lsr.w #4,d0
    and.w #7,d0
    lsl.w #3,d0
    lea displays(pc),a5
    add.w d0,a5
    move.w (a5)+,$100(a6)
    move.w (a5)+,$1fc(a6)
    move.w (a5)+,$92(a6)
    move.w (a5)+,$94(a6)
    clr.w $102(a6)
    clr.w $104(a6)
    clr.l $108(a6)
    move.w #$2c81,$8e(a6)
    move.w #$2cc1,$90(a6)
    move.l chipbuf,d0
    and.w #$fff8,d0
    moveq #7,d1
    lea $e0(a6),a5
.pt:
    move.l d0,(a5)+
    dbf d1,.pt
    move.w #$8300,$96(a6)
.line:
    move.l 4(a6),d0
    lsr.l #8,d0
    and.w #$1ff,d0
    cmp.w #$50,d0
    bne.s .line
.noplanes:
    tst.w hasfpu
""")
    put("    cmp.l maxv,d0\n    bls.s .nmax\n    move.l d0,maxv\n.nmax:\n", """    cmp.l maxv,d0
    bls.s .nmax
    move.l d0,maxv
.nmax:
    move.w #$0100,$dff096
.bw1:
    btst #6,$dff002
    bne.s .bw1
""")
    put("copy_code:\n", "    cnop 0,4\ndisplays:\n    dc.w $6200,0,$38,$d0\n    dc.w $0210,0,$38,$d0\n    dc.w $0210,3,$38,$d0\n    dc.w $c200,0,$3c,$d4\n"
        "    dc.w $c200,3,$38,$d0\ncopy_code:\n")
    # block after block (the table's tests up to a 0), the whole twice; what is done written to the file at once
    put("    ; the machine to ourselves: no other task", """    move.w #1,passe
.pass:
    lea tests(pc),a0
    move.l a0,block
.block:
    move.l 4.w,a6
    ; the machine to ourselves: no other task""")
    put("    bsr.w print_all\n", """    bsr.w print_all
    move.l dosbase,a6
    jsr -60(a6)                 ; Output
    move.l d0,d1
    jsr -360(a6)                ; Flush
    move.l nextblk,block
    move.l block,a0
    tst.l (a0)
    bne.w .block
    subq.w #1,passe
    bpl.w .pass
""")
    put("run_tests:\n    lea tests(pc),a4\n", "run_tests:\n    move.l block,a4\n")
    put(".done:\n    rts\n\nprint_all:\n", ".done:\n    addq.l #4,a4\n    move.l a4,nextblk\n    rts\n\nprint_all:\n")
    put("    lea tests(pc),a4\n    lea results,a3\n.l: move.l (a4),d0\n", "    move.l block,a4\n    lea results,a3\n.l: move.l (a4),d0\n")
    put("    tst.w series\n    beq.s .sm\n", "    move.l 4.w,a0\n    moveq #0,d0\n    move.w $128(a0),d0\n    move.l d0,24(a2)\n    tst.w series\n    beq.s .sm\n")
    put("args:       ds.l 8\n", "args:       ds.l 8\noldvec:     ds.l 1\nptrs:       ds.l 8\nblock:      ds.l 1\nnextblk:    ds.l 1\npasse:      ds.w 1\n            ds.w 1\n")
    src = re.sub(r"lea (tests|dosname|gfxname|timername|code_begin)\(pc\)", r"lea \1", src)    # too far for a word
    put("serie %s',10", "serie %s, AttnFlags $%04lx',10")
    tail = re.sub(r'"Chrono-Ecarts 1 \(Labo A1200\)"', '"Chrono-Ecarts 3 (Labo A1200)"', tail)
    tail = tail.replace("ecarts.asm: Chrono-Ecarts, written by make_ecarts.py", "ecarts3.asm: Chrono-Ecarts 3, written by make_ecarts3.py")
    tail = tail.replace('src = open(os.path.join(HERE, "fastram.asm")).read()\n', "")
    exec(compile(tail, "make_ecarts.py", "exec"))
    # a 0 after each 40 tests of the table, for the blocks, and two at its end; the machine said at each head
    out = open(sys.argv[1]).read().split("\n")
    rows = [i for i, l in enumerate(out) if re.match(r"    T (e_\d+|code_begin),m_", l)]
    for k in reversed(rows[39:-1:40]):
        out.insert(k + 1, "    dc.l 0")
    text = "\n".join(out)
    assert text.count("    dc.l 0\nm_0:") == 1
    text = text.replace("    dc.l 0\nm_0:", "    dc.l 0\n    dc.l 0\nm_0:")
    open(sys.argv[1], "w").write(text)
