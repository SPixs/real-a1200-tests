; cpu020_routines.i: the routines cpu020_points.asm and cpu020_loops.asm share after their code (written for this
; project, 27 November 2026): dmaon (six low resolution planes read), top (the start of line $40), stash (a measure
; stored), done (the values drawn, two a row, 16 big bits each, as cpu_points.s), and after the display's Copper list
; label (7 December: the trial's label Launch left, drawn under the values; it runs once they are drawn, and its code
; comes after every measured block, which keep their places).

; six low resolution planes, each line the same 40 bytes (the screen's memory), DMA on
dmaon:
    move.l a6,-(sp)
    move.l a4,d0
    add.l #SCREEN,d0
    lea $e0(a5),a6
    moveq #5,d2
.pt:
    move.l d0,(a6)+
    dbf d2,.pt
    move.l (sp)+,a6
    move.w #$6200,$100(a5)
    move.w #0,$102(a5)
    move.w #0,$104(a5)
    move.w #-40,$108(a5)
    move.w #-40,$10a(a5)
    move.w #$0038,$92(a5)
    move.w #$00d0,$94(a5)
    move.w #$2c81,$8e(a5)
    move.w #$2cc1,$90(a5)
    move.w #$8300,$96(a5)
    rts

; waits for the start of line $40, so that a measure never crosses a frame's end
top:
    move.l 4(a5),d0
    and.l #$1ff00,d0
    cmp.l #$4000,d0
    bne.s top
    rts

; the colour clocks from the beam in d6 to the beam in d7, stored at a6
stash:
    move.l d6,d0
    bsr conv
    move.l d0,d5
    move.l d7,d0
    bsr conv
    sub.l d5,d0
    move.w d0,(a6)+
    ifd MAILBOX
    and.l #$ffff,d0
    move.l d0,MAILBOX+8
    endif
    rts
; the line moves on at colour clock 2 (the A500's probes: VHPOSR $3801 at colour clock 1): at 0 and 1 the line read
; is the one before
conv:
    move.l d0,d1
    and.l #$ff,d1
    lsr.l #8,d0
    and.l #$1ff,d0
    cmp.w #2,d1
    bhs.s .line
    addq.l #1,d0
.line:
    mulu.w #227,d0
    add.l d1,d0
    rts

; the values drawn two a row, 16 big bits each (as cpu_points.s)
done:
    ifd MAILBOX
    ; MiSTer's full-system simulation (mister_sim.sh): each value went to its mailbox's +8 when measured (stash); the
    ; end ($600D0000)
    move.l #$600D0000,MAILBOX
.mbend:
    bra.s .mbend
    endif
    move.w #$7fff,$96(a5)
    move.l a4,a0
    add.l #SCREEN,a0
    move.l a0,a2
    move.w #2559,d0
.clr:
    clr.l (a0)+
    dbf d0,.clr
    move.l a4,a1
    add.l #RES,a1
    move.l a6,d7
    sub.l a1,d7
    lsr.l #1,d7
    subq.w #1,d7
    lea 320(a2),a0
    moveq #0,d5
.res:
    move.w (a1)+,d1
    move.l a0,a3
    tst.w d5
    beq.s .two
    lea 20(a3),a3
.two:
    moveq #2,d2
.three:
    move.b #$f0,(a3)
    clr.b 1(a3)
    moveq #15,d3
    lea 2(a3),a6
.four:
    btst d3,d1
    sne (a6)+
    dbf d3,.four
    lea 40(a3),a3
    dbf d2,.three
    eor.w #1,d5
    bne.s .five
    lea 160(a0),a0
.five:
    dbf d7,.res
    bsr label
    lea disp(pc),a0
    move.l a2,d0
    move.w d0,6(a0)
    swap d0
    move.w d0,2(a0)
    move.l a0,$80(a5)
    move.w d0,$88(a5)
    move.w #$8380,$96(a5)
forever:
    bra.s forever

    cnop 0,4
disp:
    dc.w $00e0,0,$00e2,0
    dc.w $0100,$1200,$0102,0,$0104,0,$0108,0,$010a,0
    dc.w $008e,$2c81,$0090,$2cc1,$0092,$0038,$0094,$00d0
    dc.w $0180,$0000,$0182,$0fff
    dc.w $ffff,$fffe

; the label Launch left at the program's start + LABEL ('LABL', a word: its length, its text; '/' starts a new line),
; drawn from the screen's line LABELY in 16 x 16 characters (cpu020_font.i), 18 a line at most, lower case as upper
; case; the mark then cleared, so that a later start from the boot disk, which leaves no label, draws none
label:
    move.l a4,a0
    add.l #LABEL,a0
    cmp.l #'LABL',(a0)
    bne.s .lend
    clr.l (a0)
    movem.l a5,-(sp)
    move.w 4(a0),d7
    lea 6(a0),a1
    move.l a2,a3
    add.l #LABELY*40+4,a3       ; a line's first character, 32 points from the left
    move.l a3,a0
    moveq #0,d6
    bra.s .lnext
.lchar:
    moveq #0,d0
    move.b (a1)+,d0
    cmp.b #'/',d0
    bne.s .lnot
    lea 18*40(a3),a3
    move.l a3,a0
    moveq #0,d6
    bra.s .lnext
.lnot:
    cmp.w #18,d6
    bhs.s .lnext
    cmp.b #'a',d0
    blo.s .lup
    cmp.b #'z',d0
    bhi.s .lup
    sub.b #32,d0
.lup:
    sub.w #32,d0
    bmi.s .lsp
    cmp.w #FONTN,d0
    blo.s .lok
.lsp:
    moveq #0,d0
.lok:
    lsl.w #5,d0
    lea font(pc),a6
    add.w d0,a6
    move.l a0,a5
    moveq #15,d5
.lrow:
    move.w (a6)+,(a5)
    lea 40(a5),a5
    dbf d5,.lrow
    addq.l #2,a0
    addq.w #1,d6
.lnext:
    dbf d7,.lchar
    movem.l (sp)+,a5
.lend:
    rts

    include "cpu020_font.i"
