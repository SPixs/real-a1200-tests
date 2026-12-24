; sondes_tas.asm: Sondes-TAS, the 68020's TAS on the A1200's chip bus (9 December 2026).
; TAS reads a byte and writes it back with bit 7 set, the two in one indivisible bus cycle (RMC). Is that write made on
; the chip bus while the DMA takes its slots, and what does TAS read from a write-only register? BAE's A1200 and
; WinUAE always write; BAE reads 0 from a write-only register on AGA. Each trial, after a delay swept from 0 up:
;  1. TAS on ADKCON's low byte ($DFF09F, write only; ADKCON cleared first): ADKCONR then shows whether the write was
;     made and what it wrote (the byte read with bit 7 set, on both halves of the word: ADKCON's SET bit is that
;     bit 7), TAS's flags (N, Z) what it read;
;  2. TAS on a byte of chip memory at 0: afterwards $80 if the write was made, 0 if it was lost.
; Each under four displays, from a Copper list of ours (FMODE 0): none, 4 lores planes, 6 lores planes, 4 hires
; planes (the planes' DMA taking every slot of the fetch). With the Blizzard, TAS on its Fast RAM as a control.
; The machine is the program's for about 3 seconds (Disable; the screen goes black: its planes hold zeros); the
; Workbench's display comes back after, and ADKCON as it was.
;   vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -o SondesTAS sondes_tas.asm
;   SondesTAS >Resultats/sondes-tas.txt
; The report: a line per trial, read by tas_read.py.

DMAX    equ 256                 ; the delays: 0 to DMAX - 1 turns of a DBF loop

; chip memory, one allocation (offsets)
O_COP   equ 0                   ; the Copper list
O_BYTE  equ 256                 ; the byte TAS hits
O_PLANE equ 512                 ; one plane of 640 x 256, shared by all six (zeros)
CHIPSZ  equ 512+20480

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
    beq.w quit
    move.l #CHIPSZ,d0
    move.l #$10003,d1           ; MEMF_PUBLIC | MEMF_CHIP | MEMF_CLEAR
    jsr -198(a6)                ; AllocMem
    move.l d0,chip
    beq.w quit
    move.l #4*DMAX*16,d0
    move.l #$10001,d1           ; MEMF_PUBLIC | MEMF_CLEAR: the results
    jsr -198(a6)
    move.l d0,res
    beq.w quit
    ; the control: 16 bytes of Fast RAM, if there is any
    moveq #4,d1                 ; MEMF_FAST
    jsr -216(a6)                ; AvailMem
    move.l d0,fastfree
    beq.s .nofast
    moveq #16,d0
    move.l #$10005,d1           ; MEMF_PUBLIC | MEMF_FAST | MEMF_CLEAR
    jsr -198(a6)
    move.l d0,fast
.nofast:
    ; the machine as the report's first lines say it
    moveq #0,d0
    move.w 296(a6),d0           ; AttnFlags
    move.l d0,args
    move.l fastfree,args+4
    moveq #0,d0
    move.w $dff010,d0           ; ADKCONR
    move.w d0,adksave
    move.l d0,args+8
    move.l #head,d1
    bsr.w say

    ; the machine to ourselves
    move.l gfxbase,a6
    jsr -456(a6)                ; OwnBlitter
    jsr -228(a6)                ; WaitBlit
    move.l 34(a6),oldview       ; gb_ActiView
    sub.l a1,a1
    jsr -222(a6)                ; LoadView(NULL)
    jsr -270(a6)                ; WaitTOF
    jsr -270(a6)
    move.l 4.w,a6
    jsr -120(a6)                ; Disable
    lea $dff000,a5
    move.w $002(a5),dmasave     ; DMACONR
    bsr.w makecop

    move.l res,a4
    moveq #0,d7                 ; the display: 0 none, 1 four planes, 2 six planes, 3 four hires planes
.cond:
    bsr.w display
    bsr.w trials
    addq.w #1,d7
    cmp.w #4,d7
    blo.s .cond
    bsr.w control

    ; the machine back
    move.w #$7FFF,$09E(a5)      ; ADKCON as it was
    move.w adksave,d0
    or.w #$8000,d0
    move.w d0,$09E(a5)
    move.w #$7FFF,$096(a5)
    move.w dmasave,d0
    or.w #$8000,d0
    move.w d0,$096(a5)
    move.l gfxbase,a0
    move.l 38(a0),$080(a5)      ; COP1LC = gb_copinit
    move.w d0,$088(a5)          ; COPJMP1
    move.l 4.w,a6
    jsr -126(a6)                ; Enable
    move.l gfxbase,a6
    move.l oldview,a1
    jsr -222(a6)                ; LoadView
    jsr -270(a6)
    jsr -270(a6)
    jsr -462(a6)                ; DisownBlitter

    ; the report
    bsr.w report
quit:
    move.l 4.w,a6
    move.l fast,d0
    beq.s .nofast
    move.l d0,a1
    moveq #16,d0
    jsr -210(a6)                ; FreeMem
.nofast:
    move.l res,d0
    beq.s .nores
    move.l d0,a1
    move.l #4*DMAX*16,d0
    jsr -210(a6)
.nores:
    move.l chip,d0
    beq.s .nochip
    move.l d0,a1
    move.l #CHIPSZ,d0
    jsr -210(a6)
.nochip:
    move.l gfxbase,d0
    beq.s .nogfx
    move.l d0,a1
    jsr -414(a6)                ; CloseLibrary
.nogfx:
    move.l dosbase,d0
    beq.s .nodos
    move.l d0,a1
    jsr -414(a6)
.nodos:
    moveq #0,d0
    rts

; The Copper list: FMODE 0, BPLCON0 (patched by `display`), the window, the fetch (patched: lores or hires), the six
; planes' pointers all on one plane of zeros, the background black.
makecop:
    move.l chip,a0
    lea O_COP(a0),a1
    move.l a1,coplist
    move.l #$01FC0000,(a1)+     ; FMODE
    move.l #$01000200,(a1)+     ; BPLCON0 (its word at coplist + 6)
    move.l #$01020000,(a1)+
    move.l #$01040000,(a1)+
    move.l #$01080000,(a1)+
    move.l #$010A0000,(a1)+
    move.l #$008E2C81,(a1)+
    move.l #$00902CC1,(a1)+
    move.l #$00920038,(a1)+     ; DDFSTRT (its word at coplist + 34)
    move.l #$009400D0,(a1)+     ; DDFSTOP (its word at coplist + 38)
    lea O_PLANE(a0),a2
    move.l a2,d0
    move.w #$00E0,d1
    moveq #5,d2
.pl:
    move.w d1,(a1)+
    swap d0
    move.w d0,(a1)+
    addq.w #2,d1
    move.w d1,(a1)+
    swap d0
    move.w d0,(a1)+
    addq.w #2,d1
    dbf d2,.pl
    move.l #$01800000,(a1)+
    move.l #$FFFFFFFE,(a1)+
    rts

; display d7 (0 to 3): our Copper list with no planes, four or six lores ones, or four hires ones; the DMA: the Copper
; and the planes, nothing else; two frames for it to take hold
display:
    move.l coplist,a0
    move.w #$0200,d0
    move.w #$0038,d1
    move.w #$00D0,d2
    cmp.w #1,d7
    bne.s .n4
    move.w #$4200,d0
.n4:
    cmp.w #2,d7
    bne.s .n6
    move.w #$6200,d0
.n6:
    cmp.w #3,d7
    bne.s .nh
    move.w #$C200,d0
    move.w #$003C,d1
    move.w #$00D4,d2
.nh:
    move.w d0,6(a0)
    move.w d1,34(a0)
    move.w d2,38(a0)
    move.w #$7FFF,$096(a5)
    move.l a0,$080(a5)
    move.w d0,$088(a5)
    move.w #$8380,$096(a5)      ; DMAEN, BPLEN, COPEN
    bsr.w frame
    bsr.w frame
    rts

; the start of a frame: line 0 seen after a line past 100
frame:
.a: move.l $004(a5),d0
    and.l #$1FF00,d0
    cmp.l #$06400,d0
    blo.s .a
.b: move.l $004(a5),d0
    and.l #$1FF00,d0
    bne.s .b
    rts

; the start of a trial: on a line from $40 to $DF, the position past $40 (a new line waited for first)
sync:
.a: move.w $006(a5),d0
    cmp.b #$10,d0
    bhs.s .a
.b: move.w $006(a5),d0
    cmp.b #$40,d0
    blo.s .b
    lsr.w #8,d0
    cmp.w #$40,d0
    blo.s .a
    cmp.w #$E0,d0
    bhs.s .a
    rts

; DMAX trials under display d7, each 16 bytes at a4: the delay, the beam before the TAS (VHPOSR), TAS's flags on
; ADKCON (the CCR: N $08, Z $04), ADKCONR after, TAS's flags in chip memory, the chip byte after, the display, 0.
trials:
    moveq #0,d5                 ; the delay
    move.l chip,a0
    lea O_BYTE(a0),a3
    lea $dff09f,a2              ; ADKCON's low byte
.trial:
    clr.b (a3)
    move.w #$7FFF,$09E(a5)      ; ADKCON: every bit cleared
    move.w d5,d6
    bsr.w sync
    ; the measured code (in the instruction cache after its first turn)
    move.w d6,d0
.dl:
    dbf d0,.dl
    move.w $006(a5),d3          ; the beam before
    move #0,ccr
    tas (a2)                    ; ADKCON's low byte
    move.w ccr,d4
    move #0,ccr
    tas (a3)                    ; the chip byte
    move.w ccr,d1
    move.w $010(a5),d2          ; ADKCONR after
    moveq #0,d0
    move.b (a3),d0              ; the chip byte after
    move.w d5,(a4)+
    move.w d3,(a4)+
    move.w d4,(a4)+
    move.w d2,(a4)+
    move.w d1,(a4)+
    move.w d0,(a4)+
    move.w d7,(a4)+
    clr.w (a4)+
    addq.w #1,d5
    cmp.w #DMAX,d5
    blo.w .trial
    rts

; The control: TAS on 16 bytes of Fast RAM at 0 (with the Blizzard), how many hold $80 after; -1 without Fast RAM.
control:
    moveq #-1,d0
    move.l fast,d1
    beq.s .done
    move.l d1,a0
    moveq #15,d1
.c: clr.b (a0)
    tas (a0)+
    dbf d1,.c
    move.l fast,a0
    moveq #0,d0
    moveq #15,d1
.n: cmp.b #$80,(a0)+
    bne.s .x
    addq.l #1,d0
.x: dbf d1,.n
.done:
    move.l d0,ctrl
    rts

; the report: the trials, then the control
report:
    move.l res,a4
    move.w #4*DMAX-1,d5
.r:
    moveq #0,d0
    move.w 12(a4),d0
    move.l d0,args              ; the display
    moveq #6-1,d1
    lea args+4,a0
.f: moveq #0,d0
    move.w (a4)+,d0
    move.l d0,(a0)+
    dbf d1,.f
    addq.l #4,a4
    move.l #m_trial,d1
    bsr.w say
    dbf d5,.r
    move.l ctrl,args
    move.l #m_ctrl,d1
    bsr.w say
    move.l #m_end,d1
    bsr.w say0
    rts

say0:
    moveq #0,d2
    bra.s say1
say:
    move.l #args,d2
say1:
    move.l dosbase,a6
    jmp -954(a6)                ; VPrintf

dosname:    dc.b 'dos.library',0
gfxname:    dc.b 'graphics.library',0
head:       dc.b 'Sondes-TAS 1 (Labo A1200): TAS du 68020 sur le bus des puces. AttnFlags $%lx, Fast RAM libre %ld, '
            dc.b 'ADKCON au depart $%lx',10
            dc.b 'T: affichage (0 aucun, 1 quatre plans, 2 six plans, 3 quatre plans haute resolution), delai, '
            dc.b 'faisceau avant, drapeaux du TAS sur ADKCON, ADKCONR apres, drapeaux du TAS en memoire chip, '
            dc.b 'octet apres',10
            dc.b 'F: TAS sur 16 octets de Fast RAM, combien valent $80 apres (-1 sans Fast RAM)',10,0
m_trial:    dc.b 'T %ld %ld %ld %ld %ld %ld %ld',10,0
m_ctrl:     dc.b 'F %ld',10,0
m_end:      dc.b 'fin',10,0
    even

    section vars,bss
dosbase:    ds.l 1
gfxbase:    ds.l 1
chip:       ds.l 1
res:        ds.l 1
fast:       ds.l 1
fastfree:   ds.l 1
ctrl:       ds.l 1
coplist:    ds.l 1
oldview:    ds.l 1
args:       ds.l 8
dmasave:    ds.w 1
adksave:    ds.w 1
