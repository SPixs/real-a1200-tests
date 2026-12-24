; sondes_collisions.asm: Sondes-Collisions, which points the A1200's Lisa compares for its collisions (9 December
; 2026). When it was written, BAE's A1200 compared the first super high resolution point of each pair only.
; Plane 1 holds a single point, swept across the line one point at a time in low, high and super high resolution;
; sprite 0 (16 low resolution points wide, SPRES low) stands over part of the sweep on lines $40 to $4F. CLXCON: plane
; 1 enabled, matching 1; no even plane enabled (playfield 2 then matches everywhere). Each trial reads CLXDAT after the
; frame's lines $2C to $5F: its bit 0 (odd planes against even planes) set if the point was compared at all, its bit 1
; (odd planes against sprite 0) if it was compared where the sprite is. Compared at every point, bit 0 is set at every
; position; at every second super high resolution point, at every second position in super high resolution; once per
; low resolution point (Minimig's 7 MHz), at every fourth there and every second in high resolution. WinUAE compares
; every point; vAmiga every point between planes and every fourth against sprites; BAE every second in super high
; resolution. A first trial per resolution without the point: bits 0 and 1 clear.
; The machine is the program's for about 7 seconds (Disable; a white point and a red sprite on black); the Workbench's
; display comes back after.
;   vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -o SondesCollisions sondes_collisions.asm
;   SondesCollisions >Resultats/sondes-collisions.txt
; The report: a line per trial, read by coll_read.py.

NTRIAL  equ 3+40+88+192         ; three controls, then the sweeps: low 4 to 43, high 8 to 95, super high 16 to 207

; chip memory, one allocation (offsets)
O_COP   equ 0                   ; the Copper list
O_SPR   equ 512                 ; sprite 0: POS, CTL, 16 lines, the end
O_NULL  equ 640                 ; sprites 1 to 7: nothing
O_PLANE equ 704                 ; plane 1's line (160 bytes in super high resolution), shown on every line
CHIPSZ  equ 1024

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
    move.l #NTRIAL*8,d0
    move.l #$10001,d1           ; MEMF_PUBLIC | MEMF_CLEAR: the results
    jsr -198(a6)
    move.l d0,res
    beq.w quit
    moveq #0,d0
    move.w 296(a6),d0           ; AttnFlags
    move.l d0,args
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
    bsr.w makespr
    bsr.w makecop
    move.w #$0041,$098(a5)      ; CLXCON: plane 1 enabled, matching 1 (CLXCON2 cleared with it)

    move.l res,a4
    moveq #0,d7                 ; the resolution: 0 low, 1 high, 2 super high
.res:
    bsr.w display
    bsr.w trials
    addq.w #1,d7
    cmp.w #3,d7
    blo.s .res

    ; the machine back
    ; CLXCON left as set here: the system does not use the collisions, and a program that does sets it itself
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

    bsr.w report
quit:
    move.l 4.w,a6
    move.l res,d0
    beq.s .nores
    move.l d0,a1
    move.l #NTRIAL*8,d0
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

; Sprite 0: VSTART $40, VSTOP $50, HSTART $91 (16 low resolution points into the window that opens at $81); 16 lines
; of colour 1 across its 16 points; then the end. Sprites 1 to 7 on an end alone.
makespr:
    move.l chip,a0
    lea O_SPR(a0),a1
    move.w #$4048,(a1)+         ; POS: VSTART $40, HSTART $91 >> 1
    move.w #$5001,(a1)+         ; CTL: VSTOP $50, HSTART's bit 0
    moveq #15,d0
.l: move.w #$FFFF,(a1)+
    clr.w (a1)+
    dbf d0,.l
    clr.l (a1)+
    clr.l O_NULL(a0)
    rts

; The Copper list: FMODE 0, BPLCON0 (patched by `display`), BPLCON3 with SPRES low, the modulos (patched: the line
; shown again on every line), the window, the fetch (patched), plane 1, the eight sprites, the colours.
makecop:
    move.l chip,a0
    lea O_COP(a0),a1
    move.l a1,coplist
    move.l #$01FC0000,(a1)+     ; FMODE
    move.l #$01001201,(a1)+     ; BPLCON0 (its word at coplist + 6)
    move.l #$01020000,(a1)+     ; BPLCON1
    move.l #$01040000,(a1)+     ; BPLCON2
    move.l #$01060C40,(a1)+     ; BPLCON3: SPRES low resolution
    move.l #$010C0011,(a1)+     ; BPLCON4
    move.l #$0108FFD8,(a1)+     ; BPL1MOD (its word at coplist + 26)
    move.l #$010AFFD8,(a1)+     ; BPL2MOD (its word at coplist + 30)
    move.l #$008E2C81,(a1)+
    move.l #$00902CC1,(a1)+
    move.l #$00920038,(a1)+     ; DDFSTRT (its word at coplist + 42)
    move.l #$009400D0,(a1)+     ; DDFSTOP (its word at coplist + 46)
    lea O_PLANE(a0),a2
    move.l a2,d0
    move.w #$00E0,(a1)+
    swap d0
    move.w d0,(a1)+
    move.w #$00E2,(a1)+
    swap d0
    move.w d0,(a1)+
    lea O_SPR(a0),a2
    move.l a2,d0
    move.w #$0120,d1
    moveq #7,d2
.sp:
    move.w d1,(a1)+
    swap d0
    move.w d0,(a1)+
    addq.w #2,d1
    move.w d1,(a1)+
    swap d0
    move.w d0,(a1)+
    addq.w #2,d1
    lea O_NULL(a0),a2
    move.l a2,d0
    dbf d2,.sp
    move.l #$01800000,(a1)+     ; COLOR00 black
    move.l #$01820FFF,(a1)+     ; COLOR01 white: the point
    move.l #$01A20F00,(a1)+     ; COLOR17 red: sprite 0
    move.l #$FFFFFFFE,(a1)+
    rts

; resolution d7 (0 to 2): BPLCON0 with one plane (and ECSENA), the fetch and the modulos; the DMA: the Copper, the
; planes and the sprites; two frames for it to take hold
display:
    move.l coplist,a0
    move.w #$1201,d0            ; low resolution
    move.w #$0038,d1
    move.w #$00D0,d2
    move.w #-40,d3
    cmp.w #1,d7
    bne.s .nh
    move.w #$9201,d0            ; high resolution
    move.w #$003C,d1
    move.w #$00D4,d2
    move.w #-80,d3
.nh:
    cmp.w #2,d7
    bne.s .ns
    move.w #$1241,d0            ; super high resolution
    move.w #$003C,d1
    move.w #$00D4,d2
    move.w #-160,d3
.ns:
    move.w d0,6(a0)
    move.w d3,26(a0)
    move.w d3,30(a0)
    move.w d1,42(a0)
    move.w d2,46(a0)
    move.w #$7FFF,$096(a5)
    move.l a0,$080(a5)
    move.w d0,$088(a5)
    move.w #$83A0,$096(a5)      ; DMAEN, BPLEN, COPEN, SPREN
    bsr.w frame
    bsr.w frame
    rts

; the start of a frame: the vertical blank's request (INTREQR's VERTB, set at line 0; the interrupts disabled, the
; request alone read). Not VPOSR and VHPOSR read as one long: two reads on the chip bus, which line 256 can fall
; between (VPOSR's bit 8 still clear, VHPOSR's line already 0): a frame seen to start there, half the trials in high
; and super high resolution lost in BAE.
frame:
    move.w #$0020,$09C(a5)      ; INTREQ: VERTB cleared
.a: btst #5,$01F(a5)            ; INTREQR: VERTB
    beq.s .a
    rts

; the trials of resolution d7, each 8 bytes at a4: the resolution, the point's place (-1 none), CLXDAT, the line it
; was read on. The point: plane 1's bit n (n = 0: the line's first point); a frame's lines $2C to $5F seen.
trials:
    moveq #-1,d5                ; the point: none first, then the sweep
    moveq #4,d6                 ; the sweep's first point and its length (sprite 0 well inside each)
    move.w #40,d4
    cmp.w #1,d7
    bne.s .t1
    moveq #8,d6
    move.w #88,d4
.t1:
    cmp.w #2,d7
    bne.s .trial
    moveq #16,d6
    move.w #192,d4
.trial:
    ; the line: zeros, and the point's bit
    move.l chip,a0
    lea O_PLANE(a0),a1
    moveq #160/4-1,d0
.z: clr.l (a1)+
    dbf d0,.z
    tst.w d5
    bmi.s .none
    lea O_PLANE(a0),a1
    move.w d5,d0
    lsr.w #3,d0
    move.w d5,d1
    not.w d1
    and.w #7,d1
    bset d1,(a1,d0.w)
.none:
    bsr.w frame                 ; line 0: before the window
    move.w $00E(a5),d0          ; CLXDAT read: cleared
.w: move.w $006(a5),d0          ; past line $60 (VHPOSR alone: the lines below 256)
    lsr.w #8,d0
    cmp.w #$60,d0
    blo.s .w
    move.w $00E(a5),d2          ; CLXDAT: the lines $2C to $5F
    move.w d7,(a4)+
    move.w d5,(a4)+
    move.w d2,(a4)+
    move.w d0,(a4)+
    ; the next point
    tst.w d5
    bpl.s .next
    move.w d6,d5                ; after the control, the sweep's first point
    bra.s .trial
.next:
    addq.w #1,d5
    move.w d6,d0
    add.w d4,d0
    cmp.w d0,d5
    blo.s .trial
    rts

; the report: a line per trial
report:
    move.l res,a4
    move.w #NTRIAL-1,d5
.r:
    lea args,a0
    move.w (a4)+,d0             ; the resolution
    ext.l d0
    move.l d0,(a0)+
    move.w (a4)+,d0             ; the point's place (-1: none)
    ext.l d0
    move.l d0,(a0)+
    moveq #0,d0
    move.w (a4)+,d0             ; CLXDAT
    move.l d0,(a0)+
    moveq #0,d0
    move.w (a4)+,d0             ; the line
    move.l d0,(a0)+
    move.l #m_trial,d1
    bsr.w say
    dbf d5,.r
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
head:       dc.b 'Sondes-Collisions 1 (Labo A1200): les points que Lisa compare. AttnFlags $%lx',10
            dc.b 'C: resolution (0 basse, 1 haute, 2 super haute), place du point (-1 aucun), CLXDAT, ligne',10,0
m_trial:    dc.b 'C %ld %ld $%lx %ld',10,0
m_end:      dc.b 'fin',10,0
    even

    section vars,bss
dosbase:    ds.l 1
gfxbase:    ds.l 1
chip:       ds.l 1
res:        ds.l 1
coplist:    ds.l 1
oldview:    ds.l 1
args:       ds.l 8
dmasave:    ds.w 1
