; cpu020_align: loops by their place in memory (6 December 2026). BAE and WinUAE 6.0.3 parted on loops out of the cache by where the code sits in the
; 68020's longwords, not by its instructions. These ten blocks are eight such loops, with the same bodies and the
; same caller (cpu020_loops.asm's method: the colour clocks around a call of a block from line $40, interrupts off,
; the cache off, CACR = 0; at each block's start d2 = 27), and its two empty measures. « At an odd word »: a nop run
; once before the loop moves the whole loop one word on. Each value less the empty measure of its alignment.
;   python3 build_disk.py cpu020_align
; The values (colour clocks; dbf 28 turns, subq ; bne 27):
;   0  empty, at an even word
;   1  dbf, at an even word
;   2  dbf, at an odd word
;   3  nop ; dbf, at an even word
;   4  nop ; dbf, at an odd word
;   5  subq ; bne.w, at an even word
;   6  subq ; bne.w, at an odd word
;   7  bra.w +8 ; subq ; bne.s, at an even word
;   8  bra.w +8 ; subq ; bne.s, at an odd word
;   9  empty, at an odd word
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

    CALLER b0,0,0,0

    rts
b0_end:
    CALLER b1,0,0,0
.l: dbf d2,.l
    rts
b1_end:
    CALLER b2,0,0,0
    nop
.l: dbf d2,.l
    rts
b2_end:
    CALLER b3,0,0,0
.l: nop
    dbf d2,.l
    rts
b3_end:
    CALLER b4,0,0,0
    nop
.l: nop
    dbf d2,.l
    rts
b4_end:
    CALLER b5,0,0,0
.l: subq.w #1,d2
    bne.w .l
    rts
b5_end:
    CALLER b6,0,0,0
    nop
.l: subq.w #1,d2
    bne.w .l
    rts
b6_end:
    CALLER b7,0,0,0
.l: bra.w .n
    nop
    nop
    nop
.n: subq.w #1,d2
    bne.s .l
    rts
b7_end:
    CALLER b8,0,0,0
    nop
.l: bra.w .n
    nop
    nop
    nop
.n: subq.w #1,d2
    bne.s .l
    rts
b8_end:
    CALLER b9,0,0,0
    nop
    rts
b9_end:
    moveq #0,d0
    movec d0,cacr
    bra.w done

    include "cpu020_routines.i"
