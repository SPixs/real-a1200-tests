; cpu020_loops: the 68020's time on an A1200 in loops and jumps (27 November 2026), for
; vasm, the second disk after cpu020_points.asm (its method: the colour clocks around a call of a block, from line
; $40, interrupts off; « cached »: CACR = 9 and the block called once before, « off »: CACR = 0); here the caller
; sits in a region's first half and the block in its second (CALLER). At each block's start d0 = 1000, d1 = 1,
; d2 = 27 (the loops' counter), a0 chip memory, a1 the ROM ($F80000), a3 = a0 + 256, a5 the chips ($DFF000).
;   python3 build_disk.py cpu020_loops
; The values (colour clocks):
;    0  empty, cached                          12  28 x move.l (a2)+,d0 (chip), cached
;    1  subq.w #1,d2 ; bne.s (27 turns), cached 13  28 x move.w d0,(a0), off
;    2  the same, off                          14  28 x nop, off
;    3  empty, off                             15  bra.s to the next ; subq ; bne.s (27 turns), cached
;    4  dbf d2 (28 turns), off                 16  the same, off
;    5  andi.w #$F,(a0) ; subq ; bne.s, off    17  28 x move.l d0,-(a2) (the stack's way), cached
;    6  the same, cached                       18  28 x tst.w (a0), cached
;    7  move.w (a0),d0 ; dbf d2, off           19  14 x move.l (a0),(a3), cached
;    8  16 x bsr.s and rts, cached             20  28 x move.w (a1),d0 (ROM), cached
;    9  the same, off                          21  16 x move.l #1,(a0), cached
;   10  28 x move.w #1,d0 (4 bytes), off       22  28 x exg d0,d1, cached
;   11  28 x move.w d1,(a5) (a chips' register), cached
; drawn as cpu020_points.asm's 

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
    move.w #$5555,(a0)
    lea 256(a0),a3
    lea $f80000,a1

    CALLER b0,9,1,0
    rts
b0_end:
    CALLER b1,9,1,0
.l: subq.w #1,d2
    bne.s .l
    rts
b1_end:
    CALLER b2,0,0,0
.l: subq.w #1,d2
    bne.s .l
    rts
b2_end:
    CALLER b3,0,0,0
    rts
b3_end:
    CALLER b4,0,0,0
.l: dbf d2,.l
    rts
b4_end:
    CALLER b5,0,0,0
.l: andi.w #$F,(a0)
    subq.w #1,d2
    bne.s .l
    rts
b5_end:
    CALLER b6,9,1,0
.l: andi.w #$F,(a0)
    subq.w #1,d2
    bne.s .l
    rts
b6_end:
    CALLER b7,0,0,0
.l: move.w (a0),d0
    dbf d2,.l
    rts
b7_end:
    CALLER b8,9,1,0
    rept 16
    bsr.s .s
    endr
    rts
.s: rts
b8_end:
    CALLER b9,0,0,0
    rept 16
    bsr.s .s
    endr
    rts
.s: rts
b9_end:
    CALLER b10,0,0,0
    rept 28
    move.w #1,d0
    endr
    rts
b10_end:
    CALLER b11,9,1,0
    rept 28
    move.w d1,(a5)
    endr
    rts
b11_end:
    CALLER b12,9,1,0
    move.l a0,a2
    rept 28
    move.l (a2)+,d0
    endr
    rts
b12_end:
    CALLER b13,0,0,0
    rept 28
    move.w d0,(a0)
    endr
    rts
b13_end:
    CALLER b14,0,0,0
    rept 28
    nop
    endr
    rts
b14_end:
    CALLER b15,9,1,0
.l: bra.w .n
.n: subq.w #1,d2
    bne.s .l
    rts
b15_end:
    CALLER b16,0,0,0
.l: bra.w .n
.n: subq.w #1,d2
    bne.s .l
    rts
b16_end:
    CALLER b17,9,1,0
    move.l a3,a2
    rept 28
    move.l d0,-(a2)
    endr
    rts
b17_end:
    CALLER b18,9,1,0
    rept 28
    tst.w (a0)
    endr
    rts
b18_end:
    CALLER b19,9,1,0
    rept 14
    move.l (a0),(a3)
    endr
    rts
b19_end:
    CALLER b20,9,1,0
    rept 28
    move.w (a1),d0
    endr
    rts
b20_end:
    CALLER b21,9,1,0
    rept 16
    move.l #1,(a0)
    endr
    rts
b21_end:
    CALLER b22,9,1,0
    rept 28
    exg d0,d1
    endr
    rts
b22_end:
    moveq #0,d0
    movec d0,cacr
    bra.w done

    include "cpu020_routines.i"
