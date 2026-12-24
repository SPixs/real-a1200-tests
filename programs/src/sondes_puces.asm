; sondes_puces.asm: Sondes-Puces, what the A1200's chips answer where the references disagree or are silent (6 December
; 2026):
;  1. a read of COPJMP1 or COPJMP2: does it restart the Copper on AGA (WinUAE has it so, and some titles start only so)?
;     A Copper list that sets INTREQ's bit 4 is put in COP1LC or COP2LC, the
;     register is read (or written, or left alone: the controls), and INTREQR is watched;
;  2. a read of a write-only register: what it returns on AGA and whether it writes (on OCS it writes the
;     bus's last word), seen on ADKCON, whose value ADKCONR gives back; each read after a known word went over
;     the chip bus;
;  3. the address space: the custom chips' mirrors, the Kickstart's at
;     $E00000, the CIAs' mirrors, the 68EC020's 24 address lines ($01000004 against $4);
;  4. the frame (version 2, 6 December): VPOSR's LOF bit and the lines of 8 frames in a row, as the Workbench shows
;     them, then after LoadView(NULL) and two WaitTOF (where Launch starts the chronos). A frame of 312 or 313 lines
;     moves the chronos' values by up to 6 colour clocks under DMA. BAE runs 313
;     (LOF 1), WinUAE 312 (LOF 0) unless VPOSW is written. Each position read as VPOSR, VHPOSR, VPOSR again (the
;     line's ninth bit is in VPOSR: a read across line 256 is read again).
; Each probe runs under Disable(); the machine is given back as it was (COP1LC from graphics' list, ADKCON). The values
; go to the standard output:  SondesPuces >Resultats/sondes-puces.txt
;   vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -o SondesPuces sondes_puces.asm

C equ $dff000

    section code,code

start:
    move.l 4.w,a6
    lea dosname(pc),a1
    moveq #36,d0
    jsr -552(a6)                ; OpenLibrary
    move.l d0,dosbase
    beq.w quit
    lea gfxname(pc),a1
    moveq #36,d0
    jsr -552(a6)
    move.l d0,gfxbase
    beq.w close_dos
    move.l #256,d0
    moveq #3,d1                 ; MEMF_PUBLIC | MEMF_CHIP
    jsr -198(a6)                ; AllocMem
    move.l d0,chip
    beq.w close_gfx
    move.l d0,a0                ; the Copper's list: INTREQ = $8010 (bit 4 set), then a WAIT that never ends
    move.l #$009c8010,(a0)+
    move.l #$fffffffe,(a0)+
    move.w #$a5a5,16(a0)        ; known words for the bus
    move.w #$5a5a,18(a0)

    move.l #head,d1
    bsr.w say0
    ; the chips' identities
    lea C,a5
    move.w 4(a5),d0             ; VPOSR: Alice's number in bits 14-8
    and.l #$7f00,d0
    lsr.l #8,d0
    move.l d0,args
    move.w $7c(a5),d0           ; DENISEID / LISAID
    and.l #$ffff,d0
    move.l d0,args+4
    move.l #f_ids,d1
    bsr.w say

    ; 1. COPJMP: four ways, twice each
    move.l #t_cop,d1
    bsr.w say0
    moveq #0,d7
.cop:
    move.l d7,d0
    bsr.w copjmp_probe
    move.l d7,d0
    and.l #3,d0
    lsl.l #2,d0
    lea copnames(pc),a0
    move.l (a0,d0.l),args
    move.l res_set,args+4
    move.l res_polls,args+8
    move.l #f_cop,d1
    bsr.w say
    addq.l #1,d7
    cmp.w #12,d7
    blo.s .cop

    ; 2. write-only registers read
    move.l #t_wo,d1
    bsr.w say0
    lea worders(pc),a4
.wo:
    move.w (a4)+,d6
    bmi.s .wodone
    move.l a4,-(sp)
    bsr.w wo_probe
    move.l (sp)+,a4
    move.w d6,d0
    and.l #$1fe,d0
    move.l d0,args
    move.l #f_wo,d1
    bsr.w say
    bra.s .wo
.wodone:
    bsr.w adk_probe
    move.l #f_adk,d1
    bsr.w say

    ; 3. the address space
    move.l #t_map,d1
    bsr.w say0
    lea mapaddrs(pc),a4
.map:
    move.l (a4)+,d6
    beq.s .mapdone
    move.l 4.w,a6
    jsr -120(a6)                ; Disable
    move.l d6,a0
    move.w (a0),d0
    move.w 2(a0),d1
    move.l 4.w,a6
    move.l d0,-(sp)
    move.l d1,-(sp)
    jsr -126(a6)                ; Enable
    move.l (sp)+,d1
    move.l (sp)+,d0
    move.l d6,args
    and.l #$ffff,d0
    and.l #$ffff,d1
    move.l d0,args+4
    move.l d1,args+8
    move.l #f_map,d1
    move.l a4,-(sp)
    bsr.w say
    move.l (sp)+,a4
    bra.s .map
.mapdone:
    ; 4. the frame, as the Workbench shows it, then after LoadView(NULL)
    move.l #t_frame,d1
    bsr.w say0
    move.l #n_wb,d1
    bsr.w say0
    bsr.w frames
    move.l gfxbase,a6
    move.l $22(a6),oldview      ; gb_ActiView
    sub.l a1,a1
    jsr -222(a6)                ; LoadView(NULL)
    jsr -270(a6)                ; WaitTOF
    jsr -270(a6)
    move.l #n_null,d1
    bsr.w say0
    bsr.w frames
    move.l gfxbase,a6
    move.l oldview,a1
    jsr -222(a6)                ; LoadView(the Workbench's view)
    jsr -270(a6)
    move.l #f_end,d1
    bsr.w say0

    move.l 4.w,a6
    move.l chip,a1
    move.l #256,d0
    jsr -210(a6)                ; FreeMem
close_gfx:
    move.l 4.w,a6
    move.l gfxbase,a1
    jsr -414(a6)
close_dos:
    move.l 4.w,a6
    move.l dosbase,a1
    jsr -414(a6)
quit:
    moveq #0,d0
    rts

say0:
    moveq #0,d2
    bra.s say1
say:
    move.l #args,d2
say1:
    move.l dosbase,a6
    jmp -954(a6)                ; VPrintf

; COPJMP probe d0: bits 1-0 the way (0 read COPJMP1, 1 read COPJMP2, 2 write COPJMP1, 3 nothing, COP1LC set);
; res_set 1 if INTREQR's bit 4 came, res_polls the INTREQR reads before it (or the limit).
copjmp_probe:
    move.l d0,d5
    and.w #3,d5
    move.l 4.w,a6
    jsr -120(a6)                ; Disable
    lea C,a5
    move.l chip,d1
    move.w #$0010,$9c(a5)       ; INTREQ: bit 4 cleared
    move.w #$0010,$9c(a5)
    cmp.w #1,d5
    beq.s .lc2
    move.l d1,$80(a5)           ; COP1LC
    bra.s .lcok
.lc2:
    move.l d1,$84(a5)           ; COP2LC
.lcok:
    tst.w d5
    bne.s .w1
    move.w $88(a5),d0           ; read COPJMP1
    bra.s .watch
.w1:
    cmp.w #1,d5
    bne.s .w2
    move.w $8a(a5),d0           ; read COPJMP2
    bra.s .watch
.w2:
    cmp.w #2,d5
    bne.s .watch
    move.w d0,$88(a5)           ; write COPJMP1 (the control that must jump)
.watch:
    move.l #2000,d2
    moveq #0,d3
.poll:
    btst #4,$1f(a5)             ; INTREQR, low byte
    bne.s .got
    addq.l #1,d3
    cmp.l d2,d3
    blo.s .poll
    moveq #0,d4
    bra.s .back
.got:
    moveq #1,d4
.back:
    ; the system's list again, at once
    move.l gfxbase,a0
    move.l $32(a0),$80(a5)      ; gb_LOFlist into COP1LC
    move.w d0,$88(a5)           ; COPJMP1
    move.w #$0010,$9c(a5)
    move.w #$0010,$9c(a5)
    move.l d4,res_set
    move.l d3,res_polls
    move.l 4.w,a6
    jmp -126(a6)                ; Enable

; A write-only register d6 read three ways: alone, after a chip write of $A5A5, after a chip read of $5A5A.
wo_probe:
    move.l 4.w,a6
    jsr -120(a6)
    lea C,a5
    move.l chip,a0
    lea 24(a0),a1
    move.w d6,d1
    and.w #$1fe,d1
    move.w (a5,d1.w),d2
    move.w #$a5a5,(a1)
    move.w (a5,d1.w),d3
    move.w 2(a1),d0
    move.w (a5,d1.w),d4
    and.l #$ffff,d2
    and.l #$ffff,d3
    and.l #$ffff,d4
    move.l d2,args+4
    move.l d3,args+8
    move.l d4,args+12
    move.l 4.w,a6
    jmp -126(a6)

; ADKCON ($9E) read: what it returns, ADKCONR before and after (a read that writes changes it); ADKCON given back.
adk_probe:
    move.l 4.w,a6
    jsr -120(a6)
    lea C,a5
    move.l chip,a0
    move.w $10(a5),d2           ; ADKCONR
    move.w #$a5a5,24(a0)        ; a known word on the bus
    move.w $9e(a5),d3           ; the write-only ADKCON, read
    move.w $10(a5),d4
    move.w #$7fff,$9e(a5)       ; given back
    move.w d2,d0
    or.w #$8000,d0
    move.w d0,$9e(a5)
    and.l #$ffff,d2
    and.l #$ffff,d3
    and.l #$ffff,d4
    move.l d2,args
    move.l d3,args+4
    move.l d4,args+8
    move.l 4.w,a6
    jmp -126(a6)

; 8 frames in a row (interrupts off): VPOSR at the start, then for each frame its LOF and its lines (its highest line
; + 1), printed after
frames:
    move.l 4.w,a6
    jsr -120(a6)                ; Disable
    lea C,a5
    bsr.w pos
    move.l d2,vstart
    move.l d0,d5                ; the line before
    moveq #-1,d4                ; the highest line of this frame (none yet: the first frame is partial)
    moveq #0,d6                 ; frames recorded
    lea frec,a4
    move.l #4000000,d7          ; reads at most
.l: bsr.w pos
    cmp.l d5,d0
    bhs.s .same
    ; a new frame: the one that ended had d4 + 1 lines (not the first, partial one)
    tst.l d4
    bmi.s .first
    addq.l #1,d4
    move.l d4,(a4)+
    move.l d2,d1
    lsr.l #8,d1
    lsr.l #7,d1
    and.l #1,d1
    move.l d1,(a4)+             ; the LOF bit of the frame that starts
    addq.l #1,d6
    cmp.w #8,d6
    beq.s .done
.first:
    moveq #0,d4
.same:
    cmp.l d4,d0
    bls.s .nomax
    move.l d0,d4
.nomax:
    move.l d0,d5
    subq.l #1,d7
    bne.s .l
.done:
    move.l d6,nframes
    move.l 4.w,a6
    jsr -126(a6)                ; Enable
    move.l vstart,d0
    and.l #$ffff,d0
    move.l d0,args
    move.l nframes,args+4
    move.l #f_fr0,d1
    bsr.w say
    lea frec,a4
    move.l nframes,d7
    beq.s .out
    subq.l #1,d7
.p: move.l (a4)+,args
    move.l (a4)+,args+4
    move.l a4,-(sp)
    move.l d7,-(sp)
    move.l #f_fr,d1
    bsr.w say
    move.l (sp)+,d7
    move.l (sp)+,a4
    dbf d7,.p
.out:
    rts

; the beam's line (d0) and VPOSR (d2): VPOSR, VHPOSR, VPOSR again, read again if the two VPOSR differ
pos:
    move.w 4(a5),d2
    move.w 6(a5),d1
    move.w 4(a5),d0
    cmp.w d0,d2
    bne.s pos
    and.l #$ffff,d2
    move.l d2,d0
    and.l #1,d0
    lsl.l #8,d0
    lsr.w #8,d1
    and.l #$ff,d1
    or.l d1,d0
    rts

copnames:
    dc.l n_rd1,n_rd2,n_wr1,n_none
; registers whose writes are harmless here (the Copper rewrites them each frame, or nothing uses them now)
worders:
    dc.w $180,$108,$140,$044,$0a8,$08e,$102,$07e,-1
; the addresses read (a word and the next), only where the Kickstart itself reads at its start (no address that might
; leave a bus cycle unanswered): the custom chips at home and at their possible mirrors ($C00000: the slow memory's
; test), the Kickstart and $F00000 (the diagnostic cartridge's test), the CIAs' data ports, the low memory and the
; Kickstart again 16 MB higher (the 68EC020 has 24 address lines)
mapaddrs:
    dc.l $dff002,$df0002,$dfe002,$de0002,$c00002,$c0001c
    dc.l $f80000,$f00000
    dc.l $bfe001,$bfe101,$bfd000,$bfd100
    dc.l $000004,$01000004,$00f80004,$01f80004
    dc.l 0

dosname:    dc.b 'dos.library',0
gfxname:    dc.b 'graphics.library',0
head:       dc.b 'Sondes-Puces 2 (Labo A1200)',10,0
f_ids:      dc.b 'Alice: identite $%02lx, Lisa: $%04lx',10,0
t_cop:      dc.b 10,'1. COPJMP: le Copper repart-il ? (INTREQ bit 4 mis par sa liste)',10,0
f_cop:      dc.b '%-28s repart %ld apres %ld lectures',10,0
n_rd1:      dc.b 'lecture de COPJMP1',0
n_rd2:      dc.b 'lecture de COPJMP2',0
n_wr1:      dc.b 'ecriture de COPJMP1 (temoin)',0
n_none:     dc.b 'rien (temoin)',0
t_wo:       dc.b 10,'2. Registres en ecriture seule, lus (seul, apres ecriture $A5A5, apres lecture $5A5A)',10,0
f_wo:       dc.b 'registre $%03lx : $%04lx $%04lx $%04lx',10,0
f_adk:      dc.b 'ADKCON lu: ADKCONR avant $%04lx, valeur lue $%04lx, ADKCONR apres $%04lx',10,0
t_map:      dc.b 10,'3. Espace d',39,'adresses (deux mots lus)',10,0
f_map:      dc.b '$%08lx : $%04lx $%04lx',10,0
t_frame:    dc.b 10,'4. Trame: bit LOF (1 longue, 0 courte) et lignes de 8 trames de suite',10,0
n_wb:       dc.b 'telle que le Workbench l',39,'affiche:',10,0
n_null:     dc.b 'apres LoadView(NULL) et deux WaitTOF (comme Launch avant les chronos):',10,0
f_fr0:      dc.b '  VPOSR au debut $%04lx, %ld trames',10,0
f_fr:       dc.b '  %ld lignes, puis LOF %ld',10,0
f_end:      dc.b 10,'Fin.',10,0
    even

    section vars,bss
dosbase:    ds.l 1
gfxbase:    ds.l 1
chip:       ds.l 1
res_set:    ds.l 1
res_polls:  ds.l 1
args:       ds.l 8
oldview:    ds.l 1
vstart:     ds.l 1
nframes:    ds.l 1
frec:       ds.l 16
