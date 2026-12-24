; sondes_lionheart.asm: Sondes-Lionheart, what the game Lionheart asks of the A1200, and an emulator easily has
; wrong (24 December 2026). No photo: each answer comes from the collisions (CLXDAT), which see
; what the screen shows, or from the beam's position read by the program.
;   F  the display's window by its lines: sprite 0 over planes of ones, on one line after another, for three windows:
;      0 the usual one; 1 the story pages' (DIWSTRT 3081, DIWSTOP 20C1, DIWHIGH 3010: its last line above its first); 2
;      the first level's (3098, 00B0, 3110). Bit 1 of CLXDAT: the plane is shown on that line.
;   S  two sprites moved nine times along a line by the Copper (the level's water): plane 1 has ones on 16 points only, at
;      one showing after another. Seen or not, by sprite 0 (0) and by sprite 1 (1).
;   P  BPL1PTL written by the Copper on a line while its planes are read: from which place in the line the first word
;      still comes from the new address (the clouds' glitch).
;   I  a Copper's interrupt request at $D5 of a line to the first instruction of its handler: colour clocks, least, middle
;      and most of 48, for five loops interrupted, without planes and beside five.
;   V  how many turns those loops make in 8 frames, the same.
; The machine is the program's for about 25 seconds (Disable); the Workbench's display comes back after.
;   vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -o SondesLionheart sondes_lionheart.asm
;   SondesLionheart >Resultats/sondes-lionheart.txt

NF      equ 3*9                 ; F: windows x lines
NS      equ 2*10                ; S: sprites x places
NP      equ 40                  ; P: the write's places
NI      equ 2*5                 ; I and V: displays x loops
NSAMP   equ 48

O_COP   equ 0                   ; the Copper list
O_ZERO  equ 1536                ; 64 bytes of zeros
O_ONES  equ 1600                ; 64 bytes of ones
O_COL   equ 1664                ; the column of S
O_DATA  equ 1728                ; what the loops read and write
CHIPSZ  equ 1792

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
    lea getvbr(pc),a5
    jsr -30(a6)                 ; Supervisor: VBR
    move.l d0,vbase
    moveq #0,d0
    move.w 296(a6),d0           ; AttnFlags
    move.l d0,args
    move.l vbase,args+4
    move.l #start,args+8        ; where the program is: chip or Fast memory
    move.l #head,d1
    bsr.w say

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
    move.w $01C(a5),intsave     ; INTENAR
    move.l chip,a0
    lea O_ONES(a0),a1
    moveq #15,d0
.o: move.l #$FFFFFFFF,(a1)+
    dbf d0,.o

    lea res,a4
    bsr.w t_window
    bsr.w t_sprites
    bsr.w t_pointer
    bsr.w t_inter

    move.w #$7FFF,$096(a5)
    move.w #$7FFF,$09A(a5)
    move.w #$7FFF,$09C(a5)
    move.w dmasave,d0
    or.w #$8000,d0
    move.w d0,$096(a5)
    move.l gfxbase,a0
    move.l 38(a0),$080(a5)      ; COP1LC = gb_copinit
    move.w d0,$088(a5)          ; COPJMP1
    move.w intsave,d0
    and.w #$3FFF,d0
    or.w #$8000,d0
    move.w d0,$09A(a5)
    move.l 4.w,a6
    jsr -126(a6)                ; Enable
    move.l gfxbase,a6
    move.l oldview,a1
    jsr -222(a6)                ; LoadView
    jsr -270(a6)
    jsr -270(a6)
    jsr -462(a6)                ; DisownBlitter
    bsr.w report
quit:
    move.l 4.w,a6
    move.l chip,d0
    beq.s .nochip
    move.l d0,a1
    move.l #CHIPSZ,d0
    jsr -210(a6)                ; FreeMem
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

getvbr:
    movec vbr,d0
    rte

; ---- the Copper list: a1 where the next instruction goes ----

; its head: one plane of low resolution, the line at d6 shown again on every line, the window d3 (DIWSTRT, DIWSTOP) and
; d4 (DIWHIGH, 0: not written), the sprites' registers clear, the colours
chead:
    move.l chip,a0
    lea O_COP(a0),a1
    move.l #$01FC0000,(a1)+     ; FMODE
    move.l #$01001200,(a1)+     ; BPLCON0
    move.l #$01020000,(a1)+
    move.l #$01040024,(a1)+
    move.l #$01060C40,(a1)+
    move.l #$010C0011,(a1)+
    move.l #$0108FFD8,(a1)+
    move.l #$010AFFD8,(a1)+
    move.l #$00920038,(a1)+
    move.l #$009400D0,(a1)+
    move.w #$008E,(a1)+
    swap d3
    move.w d3,(a1)+
    move.w #$0090,(a1)+
    swap d3
    move.w d3,(a1)+
    tst.w d4
    beq.s .nh
    move.w #$01E4,(a1)+
    move.w d4,(a1)+
.nh:
    move.w #$00E0,(a1)+
    swap d6
    move.w d6,(a1)+
    move.w #$00E2,(a1)+
    swap d6
    move.w d6,(a1)+
    move.l #$01420001,(a1)+     ; sprites 0 and 1: not armed, HSTART's bit 0 set
    move.l #$014A0001,(a1)+
    move.l #$01800000,(a1)+
    move.l #$01820FFF,(a1)+
    move.l #$01A20F00,(a1)+
    rts

; the list ended and shown, the planes' and the Copper's DMA alone; two frames for it to take hold
cshow:
    move.l #$FFFFFFFE,(a1)+
    move.w #$7FFF,$096(a5)
    move.l chip,$080(a5)
    move.w d0,$088(a5)
    move.w #$8380,$096(a5)      ; DMAEN, BPLEN, COPEN
    bsr.w frame
    bra.w frame

; the start of a frame, by the vertical blank's request
frame:
    move.w #$0020,$09C(a5)
.a: btst #5,$01F(a5)
    beq.s .a
    rts

; what CLXDAT holds after a whole frame, in d2
seen:
    bsr.w frame
    move.w $00E(a5),d0          ; cleared
    bsr.w frame
    move.w $00E(a5),d2
    rts

; ---- F: the window ----
; sprite 0 armed by the Copper on 4 lines (line 256 and on: after a WAIT for the line 255's end)
t_window:
    move.w #$0041,$098(a5)      ; CLXCON: plane 1 enabled, matching 1
    lea windows(pc),a2
    moveq #2,d7
.win:
    lea lines(pc),a3
    moveq #8,d5
.line:
    move.l (a2),d3
    move.w 4(a2),d4
    move.l chip,d6
    add.l #O_ONES,d6
    bsr.w chead
    move.w (a3)+,d0             ; the line
    move.w d0,d1
    cmp.w #256,d0
    blo.s .low
    move.l #$FFDFFFFE,(a1)+
.low:
    lsl.w #8,d1
    or.w #$0001,d1
    move.w d1,(a1)+
    move.w #$FFFE,(a1)+
    move.l #$01400060,(a1)+     ; HSTART $C1
    move.l #$0146FFFF,(a1)+
    move.l #$0144FFFF,(a1)+
    add.w #$0400,d1
    move.w d1,(a1)+
    move.w #$FFFE,(a1)+
    move.l #$01420001,(a1)+
    bsr.w cshow
    bsr.w seen
    move.w d2,(a4)+
    dbf d5,.line
    addq.l #6,a2
    dbf d7,.win
    rts

windows:
    dc.w $2C81,$2CC1,$0000
    dc.w $3081,$20C1,$3010
    dc.w $3098,$00B0,$3110
lines:  dc.w $1E,$28,$2E,$34,$60,$F0,$104,$124,$130

; ---- S: the sprites moved along the line ----
t_sprites:
    moveq #0,d7                 ; the sprite
.spr:
    move.w #$0041,d0
    tst.w d7
    beq.s .con
    move.w #$1041,d0            ; ENSP1: sprite 1 counts too
.con:
    move.w d0,$098(a5)
    moveq #0,d5                 ; the showing, 9: a column where none is
.place:
    move.l chip,a0
    lea O_COL(a0),a1
    moveq #15,d0
.z: clr.l (a1)+
    dbf d0,.z
    move.w d5,d0                ; the column: words 1, 3, 5... for sprite 0, 2, 4, 6... for sprite 1
    add.w d0,d0
    addq.w #1,d0
    add.w d7,d0
    cmp.w #9,d5
    bne.s .in
    moveq #0,d0
.in:
    add.w d0,d0
    lea O_COL(a0),a1
    move.w #$FFFF,(a1,d0.w)
    move.l #$2C812CC1,d3
    moveq #0,d4
    move.l chip,d6
    add.l #O_COL,d6
    bsr.w chead
    move.w #$602F,d1
    moveq #3,d2                 ; four lines
.ln:
    move.w d1,(a1)+
    move.w #$FFFE,(a1)+
    move.l #$0146FFFF,d0
    tst.w d7                    ; sprite 0's data empty when sprite 1 is looked for
    beq.s .d0
    clr.w d0
.d0:
    move.l d0,(a1)+
    move.w #$0144,(a1)+
    move.w d0,(a1)+
    not.w d0
    move.w #$014E,(a1)+
    move.w d0,(a1)+
    move.w #$014C,(a1)+
    move.w d0,(a1)+
    move.l #$01400048,d0
    move.l #$01480050,d3
    moveq #8,d6
.k: move.l d0,(a1)+
    move.l d3,(a1)+
    move.l #$00AE0000,(a1)+
    move.l #$00AE0000,(a1)+
    add.w #16,d0
    add.w #16,d3
    dbf d6,.k
    add.w #$0100,d1
    dbf d2,.ln
    move.l #$01420001,(a1)+
    move.l #$014A0001,(a1)+
    bsr.w cshow
    bsr.w seen
    move.w d2,(a4)+
    addq.w #1,d5
    cmp.w #10,d5
    blo.w .place
    addq.w #1,d7
    cmp.w #2,d7
    blo.w .spr
    rts

; ---- P: the plane's pointer written beside its fetch ----
; the planes of zeros but on line $60, where the Copper points them to ones from a place of the line on; sprite 0 over
; the first word
t_pointer:
    move.w #$0041,$098(a5)
    moveq #0,d5
.p:
    move.l #$2C812CC1,d3
    moveq #0,d4
    move.l chip,d6
    add.l #O_ZERO,d6
    bsr.w chead
    move.l #$5F01FFFE,(a1)+
    move.l #$01400040,(a1)+     ; HSTART $81: the middle of the first word's points
    move.l #$01460FF0,(a1)+
    move.l #$01440FF0,(a1)+
    move.w d5,d0                ; the WAIT: $21 to $6F by 2
    add.w d0,d0
    add.w #$6021,d0
    move.w d0,(a1)+
    move.w #$FFFE,(a1)+
    move.l chip,d0
    add.l #O_ONES,d0
    move.w #$00E2,(a1)+
    move.w d0,(a1)+
    move.l #$60DDFFFE,(a1)+
    move.l chip,d0
    add.l #O_ZERO,d0
    move.w #$00E2,(a1)+
    move.w d0,(a1)+
    move.l #$01420001,(a1)+
    bsr.w cshow
    bsr.w seen
    move.w d2,(a4)+
    addq.w #1,d5
    cmp.w #NP,d5
    blo.s .p
    rts

; ---- I and V: the interrupt and the loops ----
t_inter:
    move.l vbase,a0
    move.l $6C(a0),oldvec
    move.l #handler,$6C(a0)
    moveq #0,d7                 ; 0 no plane, 1 five planes
.disp:
    move.l #$2C812CC1,d3
    moveq #0,d4
    move.l chip,d6
    add.l #O_ZERO,d6
    bsr.w chead
    move.l chip,a0
    move.w #$0200,O_COP+6(a0)   ; BPLCON0
    tst.w d7
    beq.s .np
    move.w #$5200,O_COP+6(a0)
    move.w #$00E4,d1
    moveq #3,d2
.pp:
    move.w d1,(a1)+
    swap d6
    move.w d6,(a1)+
    addq.w #2,d1
    move.w d1,(a1)+
    swap d6
    move.w d6,(a1)+
    addq.w #2,d1
    dbf d2,.pp
.np:
    move.l #$5FD5FFFE,(a1)+
    move.l #$009C8010,(a1)+     ; INTREQ: the Copper's
    bsr.w cshow
    moveq #0,d5                 ; the loop
.kind:
    ; I: 48 interrupts
    lea samples,a3
    lea samples+NSAMP*8,a2
    move.w #$7FFF,$09A(a5)
    move.w #$0010,$09C(a5)
    move.w #$C010,$09A(a5)
    lea loops(pc),a0
    move.w (a0,d5.w*2),d0
    lea (a0,d0.w),a0
    movem.l d5/d7/a4,-(sp)
    move.l chip,a1
    lea O_DATA(a1),a1
    moveq #0,d6
    jsr (a0)
    movem.l (sp)+,d5/d7/a4
    move.w #$7FFF,$09A(a5)
    bsr.w spread
    ; V: the turns of 8 frames
    bsr.w frame
    lea samples,a3
    lea samples+8*8,a2
    move.w #$0010,$09C(a5)
    move.w #$C010,$09A(a5)
    movem.l d5/d7/a4,-(sp)
    move.l chip,a1
    lea O_DATA(a1),a1
    moveq #0,d6
    lea loops(pc),a0
    move.w (a0,d5.w*2),d0
    lea (a0,d0.w),a0
    jsr (a0)
    movem.l (sp)+,d5/d7/a4
    move.w #$7FFF,$09A(a5)
    move.l d6,(a4)+
    addq.w #1,d5
    cmp.w #5,d5
    blo.w .kind
    addq.w #1,d7
    cmp.w #2,d7
    blo.w .disp
    move.l vbase,a0
    move.l oldvec,$6C(a0)
    rts

; its first instruction reads the beam (VPOSR and VHPOSR), as soon as it can
handler:
    move.l $dff004,(a3)+
    move.w #$0010,$dff09c
    addq.l #4,a3
    tst.w $dff01e               ; the request gone before the return
    rte

loops:
    dc.w loop0-loops,loop1-loops,loop2-loops,loop3-loops,loop4-loops

; each turns until a3 reaches a2 (the handler moves it), d6 its turns
    cnop 0,4
loop0:                          ; in the cache
    addq.l #1,d6
    cmp.l a2,a3
    blo.s loop0
    rts
    cnop 0,4
loop1:                          ; chip memory read
    movem.l (a1),d0-d4
    addq.l #1,d6
    cmp.l a2,a3
    blo.s loop1
    rts
    cnop 0,4
loop2:                          ; chip memory written
    move.l d0,(a1)
    move.l d0,4(a1)
    move.w d0,8(a1)
    addq.l #1,d6
    cmp.l a2,a3
    blo.s loop2
    rts
    cnop 0,4
loop3:                          ; long instructions
    move.l #$12345678,d0
    divu.w #$7531,d0
    mulu.w #$1234,d0
    divs.w #$7531,d0
    addq.l #1,d6
    cmp.l a2,a3
    blo.s loop3
    rts
    cnop 0,4
loop4:                          ; the program's own memory read, and a call
    movem.l loops(pc),d0-d4
    bsr.s .r
    addq.l #1,d6
    cmp.l a2,a3
    blo.s loop4
    rts
.r: move.l d0,-(sp)
    move.l (sp)+,d0
    rts

; the 48 places read made colour clocks from line $5F's $D5, in order; least, middle and most to a4
spread:
    lea samples,a0
    lea samples,a1
    moveq #NSAMP-1,d0
.c: move.l (a0),d1
    addq.l #8,a0
    move.l d1,d2
    lsr.l #8,d2
    and.w #$1FF,d2
    sub.w #$5F,d2
    mulu.w #227,d2
    and.l #$FF,d1
    add.l d1,d2
    sub.l #$D5,d2
    move.l d2,(a1)+
    dbf d0,.c
    moveq #NSAMP-2,d3           ; in order
.b: lea samples,a0
    move.w d3,d0
.i: move.l (a0),d1
    cmp.l 4(a0),d1
    ble.s .ok
    move.l 4(a0),(a0)
    move.l d1,4(a0)
.ok:
    addq.l #4,a0
    dbf d0,.i
    dbf d3,.b
    move.l samples,(a4)+
    move.l samples+NSAMP/2*4,(a4)+
    move.l samples+(NSAMP-1)*4,(a4)+
    rts

; ---- the report ----
report:
    lea res,a4
    moveq #0,d5
.f: moveq #0,d0                 ; F window line CLXDAT
    move.w d5,d0
    divu.w #9,d0
    move.l d0,d1
    swap d1
    ext.l d1
    and.l #$FFFF,d0
    move.l d0,args
    lea lines(pc),a0
    moveq #0,d0
    move.w (a0,d1.w*2),d0
    move.l d0,args+4
    bsr.w shown
    move.l #m_f,d1
    bsr.w say
    addq.w #1,d5
    cmp.w #NF,d5
    blo.s .f
    moveq #0,d5
.s: moveq #0,d0                 ; S sprite showing seen
    move.w d5,d0
    divu.w #10,d0
    move.l d0,d1
    swap d1
    ext.l d1
    and.l #$FFFF,d0
    move.l d0,args
    move.l d1,args+4
    bsr.w shown
    move.l #m_s,d1
    bsr.w say
    addq.w #1,d5
    cmp.w #NS,d5
    blo.s .s
    moveq #0,d5
.p: moveq #0,d0                 ; P place seen
    move.w d5,d0
    add.w d0,d0
    add.w #$20,d0
    move.l d0,args
    bsr.w shown
    move.l args+8,args+4
    move.l #m_p,d1
    bsr.w say
    addq.w #1,d5
    cmp.w #NP,d5
    blo.s .p
    moveq #0,d5
.i: moveq #0,d0                 ; I planes loop least middle most turns
    move.w d5,d0
    divu.w #5,d0
    move.l d0,d1
    swap d1
    ext.l d1
    and.l #$FFFF,d0
    mulu.w #5,d0
    move.l d0,args
    move.l d1,args+4
    move.l (a4)+,args+8
    move.l (a4)+,args+12
    move.l (a4)+,args+16
    move.l (a4)+,args+20
    move.l #m_i,d1
    bsr.w say
    addq.w #1,d5
    cmp.w #NI,d5
    blo.s .i
    move.l #m_end,d1
    bra.s say0
shown:                          ; CLXDAT's bit 1 (odd planes against sprites 0 and 1)
    moveq #0,d0
    move.w (a4)+,d0
    lsr.w #1,d0
    and.w #1,d0
    move.l d0,args+8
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
head:       dc.b 'Sondes-Lionheart 1 (Labo A1200). AttnFlags $%lx, VBR $%lx, programme en $%lx',10
            dc.b 'F: fenetre (0 usuelle, 1 pages du recit, 2 niveau 1), ligne, plan visible',10
            dc.b 'S: sprite, place (9: aucune), vu',10
            dc.b 'P: place de l''ecriture de BPL1PTL, premier mot pris a la nouvelle adresse',10
            dc.b 'I: plans, boucle, delai de l''interruption (moindre, milieu, plus long), tours en 8 images',10,0
m_f:        dc.b 'F %ld %ld %ld',10,0
m_s:        dc.b 'S %ld %ld %ld',10,0
m_p:        dc.b 'P $%lx %ld',10,0
m_i:        dc.b 'I %ld %ld %ld %ld %ld %ld',10,0
m_end:      dc.b 'fin',10,0
    even

    section vars,bss
dosbase:    ds.l 1
gfxbase:    ds.l 1
chip:       ds.l 1
vbase:      ds.l 1
oldvec:     ds.l 1
oldview:    ds.l 1
args:       ds.l 8
dmasave:    ds.w 1
intsave:    ds.w 1
res:        ds.b NF*2+NS*2+NP*2+NI*16
    ds.l 2
samples:    ds.l NSAMP*2+4
