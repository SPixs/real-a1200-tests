; cpu020_shifts: the 68020's time on an A1200 for shifts and rotates by a register, and the bit loop of a decruncher
; (4 December 2026: the one of the demo Hardwired), for vasm, the third disk after cpu020_points.asm and cpu020_loops.asm
; (their method: the colour clocks around a call of a block, from line $40, interrupts off; « cached »: CACR = 9 and
; the block called once before, « off »: CACR = 0; CALLER, the caller in a region's first half and the block in its
; second). Each block starts by setting d4 = 1 and d5 = $80000000 (value 0 is that start alone).
;   python3 build_disk.py cpu020_shifts
; The values (colour clocks):
;    0  the start alone, cached                 6  28 x asl.l d4,d1, cached
;    1  28 x lsr.l d4,d5, cached                7  28 x moveq #1,d0, cached
;    2  28 x roxl.l d4,d1, cached               8  the bit loop, 28 turns, cached: lsr.l d4,d5 ; bne.s ;
;    3  28 x lsl.l #1,d1, cached                   (move.l -(a0),d5 ; roxr.l d4,d5, never taken here) ;
;    4  28 x roxl.l #1,d1, cached                  roxl.l d4,d1 ; dbra d0 (Hardwired's, $E3590)
;    5  28 x rol.l d4,d1, cached                9  the bit loop, off
;                                              10  the start alone, off
; drawn as cpu020_points.asm's 

    include "cpu020_macros.i"

START macro
    moveq #1,d4
    move.l #$80000000,d5
    endm

BITLOOP macro
    moveq #27,d0
.l\@:
    lsr.l d4,d5
    bne.s .n\@
    move.l -(a0),d5
    roxr.l d4,d5
.n\@:
    roxl.l d4,d1
    dbra d0,.l\@
    endm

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
    lea 256(a0),a0
    lea $f80000,a1

    CALLER b0,9,1,0
    START
    rts
b0_end:
    CALLER b1,9,1,0
    START
    rept 28
    lsr.l d4,d5
    endr
    rts
b1_end:
    CALLER b2,9,1,0
    START
    rept 28
    roxl.l d4,d1
    endr
    rts
b2_end:
    CALLER b3,9,1,0
    START
    rept 28
    lsl.l #1,d1
    endr
    rts
b3_end:
    CALLER b4,9,1,0
    START
    rept 28
    roxl.l #1,d1
    endr
    rts
b4_end:
    CALLER b5,9,1,0
    START
    rept 28
    rol.l d4,d1
    endr
    rts
b5_end:
    CALLER b6,9,1,0
    START
    rept 28
    asl.l d4,d1
    endr
    rts
b6_end:
    CALLER b7,9,1,0
    START
    rept 28
    moveq #1,d0
    endr
    rts
b7_end:
    CALLER b8,9,1,0
    START
    BITLOOP
    rts
b8_end:
    CALLER b9,0,0,0
    START
    BITLOOP
    rts
b9_end:
    CALLER b10,0,0,0
    START
    rts
b10_end:
    moveq #0,d0
    movec d0,cacr
    bra.w done

    include "cpu020_routines.i"
