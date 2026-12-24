; cpu020_points: the 68020's time on an A1200 (27 November 2026), for vasm:
;   python3 build_disk.py cpu020_points
; Run with the Kickstart 1.3 on an A1200 (2 MB of chip memory, no Fast RAM), as vAmigaTS's tests are. Each value is
; the colour clocks between two reads of the beam (VPOSR and VHPOSR as one long) around a call of a block of
; instructions, from line $40, interrupts off. A block and its caller share a region of 256 bytes, the block in the
; first half and the caller in the second: on the 68020's cache (64 longwords on the address's bits 7 to 2) they never
; take each other's entries. « cached »: CACR = 9 (the cache cleared and on) and the block called once before the
; measure, which then runs from the cache; « off »: CACR = 0. « DMA »: six low resolution planes read (DDF $38 to $D0,
; each line the same 40 bytes again), the measure among them. The registers: a0 chip memory, a2 = a0 + 2, a1 the
; ROM ($F80000), a3 the CIA A ($BFE001), d1 = 1 and d0 = 1000 at each block's start. The values (colour clocks):
;    0  empty, cached              14  56 x move.b (a3),d0 (CIA), cached
;    1  56 x moveq #1,d0, cached   15  dbf d2 looping 28 times, cached
;    2  56 x add.l d1,d0           16  empty, off
;    3  56 x lsl.l #8,d0           17  56 x moveq #1,d0, off
;    4  56 x nop                   18  56 x move.l (a0),d0, off
;    5  16 x move.l #imm,d0        19  56 x move.l d0,(a0), off
;    6  16 x mulu.w d1,d0          20  empty, cached, DMA
;    7  16 x divu.w d1,d0          21  56 x moveq #1,d0, cached, DMA
;    8  56 x move.l d0,(a0)        22  56 x move.l (a0),d0, cached, DMA
;    9  56 x move.l (a0),d0        23  56 x move.l d0,(a0), cached, DMA
;   10  56 x move.w (a0),d0        24  empty, off, DMA
;   11  56 x move.l (a2),d0 (odd word)   25  56 x moveq #1,d0, off, DMA
;   12  56 x move.l (a1),d0 (ROM)  26  56 x move.w d0,(a0), cached
;   13  28 x move.w 6(a5),d0 (VHPOSR), cached
; drawn two a row, 16 big bits each, as cpu_points.s does .

    include "cpu020_macros.i"

prog:
    lea super(pc),a0
    move.l a0,$80
    trap #0
super:
    move.w #$2700,sr
    lea $dff000,a5
    move.w #$7fff,$9a(a5)
    move.w #$7fff,$9c(a5)
    move.w #$7fff,$96(a5)
    lea prog(pc),a4
    move.l a4,a6
    add.l #RES,a6
    move.l a4,a0
    add.l #SCRATCH,a0
    lea 2(a0),a2
    lea $f80000,a1
    lea $bfe001,a3

    UNIT 0,<nop>,9,1,0
    UNIT 56,<moveq #1,d0>,9,1,0
    UNIT 56,<add.l d1,d0>,9,1,0
    UNIT 56,<lsl.l #8,d0>,9,1,0
    UNIT 56,<nop>,9,1,0
    UNIT 16,<move.l #$12345678,d0>,9,1,0
    UNIT 16,<mulu.w d1,d0>,9,1,0
    UNIT 16,<divu.w d1,d0>,9,1,0
    UNIT 56,<move.l d0,(a0)>,9,1,0
    UNIT 56,<move.l (a0),d0>,9,1,0
    UNIT 56,<move.w (a0),d0>,9,1,0
    UNIT 56,<move.l (a2),d0>,9,1,0
    UNIT 56,<move.l (a1),d0>,9,1,0
    UNIT 28,<move.w 6(a5),d0>,9,1,0
    UNIT 56,<move.b (a3),d0>,9,1,0
    LOOPUNIT 28,9,1
    UNIT 0,<nop>,0,0,0
    UNIT 56,<moveq #1,d0>,0,0,0
    UNIT 56,<move.l (a0),d0>,0,0,0
    UNIT 56,<move.l d0,(a0)>,0,0,0
    UNIT 0,<nop>,9,1,1
    UNIT 56,<moveq #1,d0>,9,1,1
    UNIT 56,<move.l (a0),d0>,9,1,1
    UNIT 56,<move.l d0,(a0)>,9,1,1
    UNIT 0,<nop>,0,0,1
    UNIT 56,<moveq #1,d0>,0,0,1
    UNIT 56,<move.w d0,(a0)>,9,1,0
    moveq #0,d0
    movec d0,cacr
    bra.w done

    include "cpu020_routines.i"
