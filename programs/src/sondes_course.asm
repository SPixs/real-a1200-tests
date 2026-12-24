; sondes_course.asm: Sondes-Course, the 68020 against the Blitter (7 December 2026).
; Two questions no emulator can answer, asked of the real A1200:
; 1. The race. When, after BLTSIZE, does the Blitter read a word's C, and when does it write that word's D? A blit
;    turns a line of 64 words over in place (C and D the same area, D = NOT C); after a delay swept from 0 up, the
;    68020 writes NEW into word 24. Afterwards the word holds NOT NEW (written before C's read), NOT OLD (between C's
;    read and D's write: the write is lost) or NEW (after D's write). Two channel sets: A, B, C and D (BLTCON0 $0F55:
;    the HRM's diagrams read C at a word's third step) and C and D ($0355: its second).
; 2. The pace. How many colour clocks the 68020 takes for 256 longword writes, and for 256 reads, of chip memory:
;    alone, and beside a long blit (A, B, C and D, 32 lines of 64 words).
; Each under three displays, from a Copper list of ours (FMODE 0): none, 4 lores planes, 6 lores planes.
; The beam's position (VPOSR and VHPOSR read as one long) dates each trial; colour clocks = line x 227 + position.
; The machine is the program's for about 5 seconds (Disable; the screen goes black: its planes hold zeros); the
; Workbench's display comes back after.
;   vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -o SondesCourse sondes_course.asm
;   SondesCourse >Resultats/sondes-course.txt
; The report: a line per trial; its first lines name the columns.

DMAX    equ 512                 ; the race's delays: 0 to DMAX - 1 turns of a DBF loop
KWORD   equ 24                  ; the word the 68020 writes
OLD     equ $1234
NEW     equ $5678
NPACE   equ 8                   ; the pace's repeats

; chip memory, one allocation (offsets)
O_COP   equ 0                   ; the Copper list
O_AREA  equ 256                 ; the race's line of 64 words
O_SRC   equ 512                 ; A's and B's 64 words (zeros)
O_PACE  equ 1024                ; the 68020's 256 longs
O_BIG   equ 2048                ; the pace's blit: 32 lines of 64 words (4 KB)
O_PLANE equ 8192                ; one plane of 320 x 256, shared by all six (zeros)
CHIPSZ  equ 8192+10240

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
    move.l #2*3*DMAX*8+3*4*NPACE*16,d0
    move.l #$10001,d1           ; MEMF_PUBLIC | MEMF_CLEAR: the results
    jsr -198(a6)
    move.l d0,res
    beq.w quit
    ; the machine as the report's first lines say it
    moveq #0,d0
    move.w 296(a6),d0           ; AttnFlags
    move.l d0,args
    moveq #4,d1                 ; MEMF_FAST
    jsr -216(a6)                ; AvailMem
    move.l d0,args+4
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
    moveq #0,d7                 ; the display: 0 none, 1 four planes, 2 six planes
.cond:
    bsr.w display
    move.w #$0F55,d6            ; A, B, C and D
    bsr.w race
    move.w #$0355,d6            ; C and D
    bsr.w race
    bsr.w pace
    addq.w #1,d7
    cmp.w #3,d7
    blo.s .cond

    ; the machine back
    bsr.w waitblit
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
    move.l res,d0
    beq.s .nores
    move.l d0,a1
    move.l #2*3*DMAX*8+3*4*NPACE*16,d0
    jsr -210(a6)                ; FreeMem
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

; The Copper list: FMODE 0, BPLCON0 (patched by `display`), the window and fetch of a lores screen, the six planes'
; pointers all on one plane of zeros, the background black.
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
    move.l #$00920038,(a1)+
    move.l #$009400D0,(a1)+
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

; display d7 (0, 1, 2): our Copper list with no planes, four or six; the DMA: the Copper, the planes, the Blitter (no
; BLTPRI), nothing else; two frames for it to take hold
display:
    bsr.w waitblit
    move.l coplist,a0
    move.w #$0200,d0
    cmp.w #1,d7
    bne.s .n4
    move.w #$4200,d0
.n4:
    cmp.w #2,d7
    bne.s .n6
    move.w #$6200,d0
.n6:
    move.w d0,6(a0)
    move.w #$7FFF,$096(a5)
    move.l a0,$080(a5)
    move.w d0,$088(a5)
    move.w #$83C0,$096(a5)      ; DMAEN, BPLEN, COPEN, BLTEN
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

waitblit:
    tst.w $002(a5)
.w: btst #6,$002(a5)
    bne.s .w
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

; The race, BLTCON0 d6, under display d7: DMAX trials, each 8 bytes at a4 (the delay, the beam after BLTSIZE, after
; the 68020's write, the word after the blit; the beam as VHPOSR, its line's bit 8 left out: every trial on lines
; $40 to $E2).
race:
    moveq #0,d5                 ; the delay
.trial:
    bsr.w waitblit
    move.l chip,a0
    lea O_AREA(a0),a2
    move.l a2,a1
    move.l #OLD<<16|OLD,d0
    moveq #31,d1
.fill:
    move.l d0,(a1)+
    dbf d1,.fill
    move.w d6,$040(a5)          ; BLTCON0
    move.w #0,$042(a5)          ; BLTCON1
    move.l #$FFFFFFFF,$044(a5)  ; BLTAFWM, BLTALWM
    move.l a2,$048(a5)          ; BLTCPT
    lea O_SRC(a0),a1
    move.l a1,$04C(a5)          ; BLTBPT
    move.l a1,$050(a5)          ; BLTAPT
    move.l a2,$054(a5)          ; BLTDPT
    move.l #0,$060(a5)          ; BLTCMOD, BLTBMOD
    move.l #0,$064(a5)          ; BLTAMOD, BLTDMOD
    lea 2*KWORD(a2),a3
    move.w d5,d2
    bsr.w sync
    ; the measured code (in the instruction cache after its first turn)
    move.w #$0040,$058(a5)      ; BLTSIZE: 1 line of 64 words
    move.w $006(a5),d3          ; the beam after BLTSIZE
    move.w d2,d0
.dl:
    dbf d0,.dl
    move.w #NEW,(a3)
    move.w $006(a5),d4          ; the beam after the write
    bsr.w waitblit
    move.w d5,(a4)+
    move.w d3,(a4)+
    move.w d4,(a4)+
    move.w (a3),(a4)+
    addq.w #1,d5
    cmp.w #DMAX,d5
    blo.w .trial
    rts

; The pace under display d7: NPACE times each of four runs, each 16 bytes at a4: the kind (0 writes alone, 1 writes
; beside the blit, 2 reads alone, 3 reads beside the blit), the beam before the 68020's 256 accesses, after them, and
; at the blit's end (0 alone), as VPOSR:VHPOSR longs ($1FFFF: line and position).
pace:
    moveq #0,d5                 ; the kind
.kind:
    moveq #NPACE-1,d4
.rep:
    bsr.w waitblit
    move.l chip,a0
    lea O_BIG(a0),a1
    move.w #$0FCA,$040(a5)      ; A, B, C and D (D = A ? B : C)
    move.w #0,$042(a5)
    move.l #$FFFFFFFF,$044(a5)
    move.l a1,$048(a5)
    move.l a1,$04C(a5)
    move.l a1,$050(a5)
    move.l a1,$054(a5)
    move.l #0,$060(a5)
    move.l #0,$064(a5)
    lea O_PACE(a0),a2
    move.l #$11111111,d1
    bsr.w sync
    move.l $004(a5),d2          ; before
    btst #0,d5
    beq.s .alone
    move.w #$0800,$058(a5)      ; BLTSIZE: 32 lines of 64 words
    move.l $004(a5),d2          ; before (after BLTSIZE)
.alone:
    moveq #15,d0
    btst #1,d5
    bne.s .reads
.w16:
    rept 16
    move.l d1,(a2)+
    endr
    dbf d0,.w16
    bra.s .done
.reads:
.r16:
    rept 16
    move.l (a2)+,d3
    endr
    dbf d0,.r16
.done:
    move.l $004(a5),d3          ; after
    moveq #0,d0
    btst #0,d5
    beq.s .noblit
    tst.w $002(a5)
.bw:
    btst #6,$002(a5)
    bne.s .bw
    move.l $004(a5),d0          ; the blit's end (as the 68020 sees BBUSY clear)
.noblit:
    and.l #$1FFFF,d2
    and.l #$1FFFF,d3
    and.l #$1FFFF,d0
    move.l d5,(a4)+
    move.l d2,(a4)+
    move.l d3,(a4)+
    move.l d0,(a4)+
    dbf d4,.rep
    addq.w #1,d5
    cmp.w #4,d5
    blo.w .kind
    rts

; the report: the race's trials, then the pace's runs
report:
    move.l res,a4
    moveq #0,d7
.cond:
    moveq #0,d6
.set:
    moveq #0,d5
.r:
    move.l d7,args
    move.l d6,args+4
    moveq #0,d0
    move.w (a4)+,d0
    move.l d0,args+8
    move.w (a4)+,d0
    move.l d0,args+12
    move.w (a4)+,d0
    move.l d0,args+16
    move.w (a4)+,d0
    move.l d0,args+20
    move.l #m_race,d1
    bsr.w say
    addq.w #1,d5
    cmp.w #DMAX,d5
    blo.s .r
    addq.w #1,d6
    cmp.w #2,d6
    blo.s .set
    moveq #4*NPACE-1,d5
.p:
    move.l d7,args
    move.l (a4)+,args+4
    move.l (a4)+,args+8
    move.l (a4)+,args+12
    move.l (a4)+,args+16
    move.l #m_pace,d1
    bsr.w say
    dbf d5,.p
    addq.w #1,d7
    cmp.w #3,d7
    blo.w .cond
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
head:       dc.b 'Sondes-Course 1 (Labo A1200): le 68020 contre le Blitter. AttnFlags $%lx, Fast RAM libre %ld',10
            dc.b 'course: affichage (0 aucun, 1 quatre plans, 2 six plans), canaux (0 ABCD, 1 CD), delai, '
            dc.b 'faisceau apres BLTSIZE, apres l',39,'ecriture, mot final',10
            dc.b 'allure: affichage, sorte (0 ecritures seules, 1 ecritures et blit, 2 lectures seules, '
            dc.b '3 lectures et blit), faisceau avant, apres, fin du blit',10,0
m_race:     dc.b 'C %ld %ld %ld %ld %ld %ld',10,0
m_pace:     dc.b 'P %ld %ld %ld %ld %ld',10,0
m_end:      dc.b 'fin',10,0
    even

    section vars,bss
dosbase:    ds.l 1
gfxbase:    ds.l 1
chip:       ds.l 1
res:        ds.l 1
coplist:    ds.l 1
oldview:    ds.l 1
args:       ds.l 6
dmasave:    ds.w 1
