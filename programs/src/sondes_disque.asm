; sondes_disque.asm: Sondes-Disque, how long Paula's WORDEQUAL stays set when the disk's sync word passes the head
; (6 December 2026). A Copylock's loop takes 6.8 us a turn: were the bit set for one bit cell only, 2 us, it would miss
; the sync 2 times in 3.
; Any floppy with AmigaDOS tracks in DF0: will do (an ADF written by EcrireADF too). trackdisk.device starts the motor
; and puts the head on track 0; then, the machine to itself for about half a second (Disable), the drive selected
; again (trackdisk deselects it after each command, and a deselected drive sends Paula nothing), DSKSYNC $4489, ADKCON
; as trackdisk reads (MFM precompensation's bit, WORDSYNC, FAST), and DSKBYTR is read as fast as the 68020 can: each
; change of WORDEQUAL (its bit 12) is noted with the beam's position (VPOSR, VHPOSR). The results go to the standard
; output: each pulse's length in colour clocks (0.28 us), the time from the pulse before, and the loop's own period.
;   vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -o SondesDisque sondes_disque.asm
;   SondesDisque >Resultats/sondes-disque.txt

MAXEDGES equ 160

    section code,code

start:
    move.l 4.w,a6
    lea dosname(pc),a1
    moveq #36,d0
    jsr -552(a6)
    move.l d0,dosbase
    beq.w quit
    move.l #1024,d0
    moveq #3,d1                 ; MEMF_PUBLIC | MEMF_CHIP: trackdisk's read lands here
    jsr -198(a6)
    move.l d0,buf
    beq.w quit
    move.l #head,d1
    bsr.w say0
    move.l dosbase,a6
    move.l #df0,d1
    moveq #-1,d2
    jsr -726(a6)                ; Inhibit(DF0:, TRUE)
    move.l 4.w,a6
    jsr -666(a6)                ; CreateMsgPort
    move.l d0,port
    beq.w out_inhibit
    move.l d0,a0
    moveq #56,d0
    jsr -654(a6)                ; CreateIORequest
    move.l d0,io
    beq.w out_port
    lea tdname(pc),a0
    moveq #0,d0
    move.l io,a1
    moveq #0,d1
    jsr -444(a6)                ; OpenDevice
    tst.l d0
    bne.w out_io
    moveq #14,d0                ; TD_CHANGESTATE
    bsr.w doio
    tst.l 32(a1)
    beq.s .disk
    move.l #m_nodisk,d1
    bsr.w say0
    bra.w out_dev
.disk:
    ; track 0 read (the motor on, the head on track 0; an unreadable disk is told but measured all the same)
    move.l buf,40(a1)
    move.l #512,36(a1)
    clr.l 44(a1)
    moveq #2,d0                 ; CMD_READ
    bsr.w doio
    move.b 31(a1),d0
    ext.w d0
    ext.l d0
    move.l d0,args
    move.l #m_read,d1
    bsr.w say
    move.l io,a1
    move.l #1,36(a1)
    moveq #9,d0                 ; TD_MOTOR on
    bsr.w doio

    ; the measure
    move.l 4.w,a6
    jsr -120(a6)                ; Disable
    lea $dff000,a5
    move.w $10(a5),adksave      ; ADKCONR
    move.b $bfd100,prbsave      ; CIA-B's PRB: trackdisk leaves the drive deselected (its motor latched on)
    move.b #$77,$bfd100         ; DF0: selected, the motor kept on (MTR 0), side 0, the step line high
    move.w #$4000,$24(a5)       ; DSKLEN: no DMA
    move.w #$4489,$7e(a5)       ; DSKSYNC
    move.w #$7f00,$9e(a5)       ; ADKCON: the disk's bits cleared
    move.w #$9500,$9e(a5)       ; MFMPREC, WORDSYNC, FAST
    ; the loop's period first: the same loop, its mask 0 (no edge), 20,000 turns
    moveq #0,d3
    moveq #0,d4
    move.l #20000,d7
    move.l 4(a5),calstart
.c: move.w $1a(a5),d0
    and.w d4,d0
    cmp.w d3,d0
    bne.s .cx
    subq.l #1,d7
    bne.s .c
.cx:
    move.l 4(a5),calend
    lea edges,a4
    moveq #0,d3                 ; WORDEQUAL as last seen
    move.w #$1000,d4            ; its bit
    moveq #0,d6                 ; edges
    move.l #3000000,d7          ; the loop's turns at most
.l: move.w $1a(a5),d0           ; DSKBYTR
    and.w d4,d0
    cmp.w d3,d0
    bne.s .edge
    subq.l #1,d7
    bne.s .l
    bra.s .done
.edge:
    move.l 4(a5),(a4)+          ; VPOSR and VHPOSR
    move.l d7,(a4)+
    move.w d0,d3
    addq.w #1,d6
    cmp.w #MAXEDGES,d6
    blo.s .l
.done:
    move.l d7,lastturn
    move.w d6,nedges
    move.b prbsave,$bfd100
    move.w #$7f00,$9e(a5)
    move.w adksave,d0
    or.w #$8000,d0
    move.w d0,$9e(a5)
    move.l 4.w,a6
    jsr -126(a6)                ; Enable

    move.l io,a1
    clr.l 36(a1)
    moveq #9,d0                 ; TD_MOTOR off
    bsr.w doio
    bsr.w report
out_dev:
    move.l 4.w,a6
    move.l io,a1
    jsr -450(a6)                ; CloseDevice
out_io:
    move.l 4.w,a6
    move.l io,a0
    jsr -660(a6)                ; DeleteIORequest
out_port:
    move.l 4.w,a6
    move.l port,a0
    jsr -672(a6)                ; DeleteMsgPort
out_inhibit:
    move.l dosbase,a6
    move.l #df0,d1
    moveq #0,d2
    jsr -726(a6)                ; Inhibit(DF0:, FALSE)
    move.l 4.w,a6
    move.l buf,a1
    move.l #1024,d0
    jsr -210(a6)
quit:
    moveq #0,d0
    rts

; a position in colour clocks within the frame: (V8..V0) * 227 + H
pos:                            ; d0: the long of VPOSR:VHPOSR -> d0
    move.l d0,d1
    swap d1
    and.l #1,d1
    lsl.l #8,d1
    move.l d0,d2
    lsr.w #8,d2
    and.l #$ff,d2
    or.l d2,d1
    mulu.w #227,d1
    and.l #$ff,d0
    add.l d1,d0
    rts

; d0 = d1 - d2 positions, a frame (313 lines) added if it went round
span:
    sub.l d2,d1
    bpl.s .ok
    add.l #313*227,d1
.ok:
    move.l d1,d0
    rts

report:
    moveq #0,d0
    move.w nedges,d0
    move.l d0,args
    move.l #m_edges,d1
    bsr.w say
    ; the loop's period
    move.l calstart,d0
    bsr.w pos
    move.l d0,d5
    move.l calend,d0
    bsr.w pos
    move.l d0,d1
    move.l d5,d2
    bsr.w span
    move.l #20000,args
    move.l d0,args+4
    move.l #m_loop,d1
    bsr.w say
    cmp.w #4,nedges
    blo.w .none
    ; each pulse: rise, fall; its length and the time since the rise before
    move.l #m_cols,d1
    bsr.w say0
    lea edges,a4
    moveq #0,d7
    move.l #-1,prevrise
.p: moveq #0,d0
    move.w nedges,d0
    subq.l #1,d0
    cmp.l d0,d7
    bge.s .end
    move.l (a4,d7.l*8),d0       ; a rise (WORDEQUAL set: edges 0, 2, 4...)
    bsr.w pos
    move.l d0,d5
    move.l 8(a4,d7.l*8),d0      ; its fall
    bsr.w pos
    move.l d0,d1
    move.l d5,d2
    bsr.w span
    move.l d0,args+4
    move.l d7,d0
    lsr.l #1,d0
    move.l d0,args
    moveq #-1,d0
    move.l prevrise,d2
    bmi.s .first
    move.l d5,d1
    bsr.w span
.first:
    move.l d0,args+8
    move.l d5,prevrise
    move.l #m_pulse,d1
    bsr.w say
    addq.l #2,d7
    bra.s .p
.end:
    rts
.none:
    move.l #m_none,d1
    bra.w say0

say0:
    moveq #0,d2
    bra.s say1
say:
    move.l #args,d2
say1:
    move.l dosbase,a6
    jmp -954(a6)                ; VPrintf

doio:
    move.l io,a1
    move.w d0,28(a1)
    clr.b 30(a1)
    move.l 4.w,a6
    jsr -456(a6)
    move.l io,a1
    rts

dosname:    dc.b 'dos.library',0
tdname:     dc.b 'trackdisk.device',0
df0:        dc.b 'DF0:',0
head:       dc.b 'Sondes-Disque 1 (Labo A1200): WORDEQUAL, en cycles couleur (0,28 us)',10,0
m_nodisk:   dc.b 'Pas de disquette dans DF0: : mettez-en une (n',39,'importe laquelle) et relancez.',10,0
m_read:     dc.b 'lecture de la piste 0 par trackdisk: erreur %ld (0: bonne)',10,0
m_edges:    dc.b 'changements de WORDEQUAL vus: %ld',10,0
m_loop:     dc.b 'boucle: %ld tours en %ld cycles couleur',10,0
m_cols:     dc.b 'impulsion  duree  depuis la precedente',10,0
m_pulse:    dc.b '%9ld %6ld %9ld',10,0
m_none:     dc.b 'Trop peu de changements: la disquette tourne-t-elle ? (moteur, piste lisible)',10,0
    even

    section vars,bss
dosbase:    ds.l 1
buf:        ds.l 1
port:       ds.l 1
io:         ds.l 1
args:       ds.l 4
adksave:    ds.w 1
prbsave:    ds.b 1
    even
nedges:     ds.w 1
lastturn:   ds.l 1
calstart:   ds.l 1
calend:     ds.l 1
prevrise:   ds.l 1
edges:      ds.l 2*MAXEDGES
