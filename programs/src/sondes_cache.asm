; sondes_cache.asm: Sondes-Cache, when the 68020's MOVEC to CACR clears its instruction cache, against the fetch of
; the next JSR's target (6 December 2026). On vAmigaTS's photo of an A1200 (cacheflush), a line filled by
; a JSR's target fetch does not stay valid when the MOVEC that cleared the cache just before it straddles two
; longwords; BAE, Moira and WinUAE clear at once, so the line stays.
; Each block, copied to a 256-byte aligned buffer (in chip memory, and in Fast RAM if there is some) and run in
; supervisor mode with the interrupts off and the cache on:
;   T := MOVEQ #1,D0; RTS   JSR T   (T's line in the cache, version 1)
;   T := MOVEQ #2,D0         (memory only)
;   [a NOP, so that the MOVEC straddles two longwords]  MOVEC D1,CACR (enable + clear)  [K NOPs]  JSR T -> r1
;   T := MOVEQ #3,D0         JSR T -> r2
; r1 1: the old line served (no clear before the fetch); 2: cleared, then fetched. r2 2: the line filled by the
; fetch after the MOVEC stayed; 3: it was cleared after it was filled. T sits at $80 or $82 in the buffer, the block
; at 0 (they never share a cache line). The control without the MOVEC must give r1 = 1, r2 = 1.
;   vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -o SondesCache sondes_cache.asm
;   SondesCache >Resultats/sondes-cache.txt

    section code,code

start:
    move.l 4.w,a6
    lea dosname(pc),a1
    moveq #36,d0
    jsr -552(a6)
    move.l d0,dosbase
    beq.w quit
    move.l #1024,d0
    moveq #3,d1                 ; MEMF_PUBLIC | MEMF_CHIP
    jsr -198(a6)
    move.l d0,chipbuf
    beq.w quit
    move.l #1024,d0
    moveq #5,d1                 ; MEMF_PUBLIC | MEMF_FAST
    jsr -198(a6)
    move.l d0,fastbuf
    move.l #head,d1
    bsr.w say0
    lea blocks(pc),a4
    moveq #0,d7                 ; the block
.blk:
    move.l (a4,d7.w*8),d0
    beq.w .done
    moveq #0,d6                 ; 0 chip T+0, 1 chip T+2, 2 fast T+0, 3 fast T+2
.run:
    move.l chipbuf,d0
    cmp.w #2,d6
    blo.s .mem
    move.l fastbuf,d0
    beq.w .skip
.mem:
    add.l #255,d0
    and.l #$ffffff00,d0         ; the aligned buffer
    move.l d0,a0
    move.l d0,runbuf
    ; the block copied to its start
    move.l (a4,d7.w*8),a1
    move.l 4(a4,d7.w*8),d0
    sub.l a1,d0
    lsr.l #1,d0
    subq.l #1,d0
.cp:
    move.w (a1)+,(a0)+
    dbf d0,.cp
    move.l runbuf,a0
    lea $80(a0),a0
    btst #0,d6
    beq.s .t0
    addq.l #2,a0
.t0:
    move.l a0,target
    move.l 4.w,a6
    lea super(pc),a5
    jsr -30(a6)                 ; Supervisor
    ; the line: block, place, r1, r2
    move.l d7,args
    move.l d6,d0
    and.l #1,d0
    add.l d0,d0
    move.l d0,args+8            ; T's offset in its longword
    move.l #n_chip,args+4
    cmp.w #2,d6
    blo.s .c
    move.l #n_fast,args+4
.c: move.l res,args+12
    move.l res+4,args+16
    move.l #line,d1
    bsr.w say
.skip:
    addq.w #1,d6
    cmp.w #4,d6
    blo.w .run
    addq.w #1,d7
    bra.w .blk
.done:
    move.l #legend,d1
    bsr.w say0
    move.l 4.w,a6
    move.l chipbuf,a1
    move.l #1024,d0
    jsr -210(a6)
    move.l fastbuf,d0
    beq.s quit
    move.l d0,a1
    move.l #1024,d0
    jsr -210(a6)
quit:
    moveq #0,d0
    rts

; In supervisor mode: interrupts off, the cache cleared and on, the block run, CACR given back.
super:
    ori.w #$0700,sr
    movem.l d0-d7/a0-a6,-(sp)
    movec cacr,d0
    move.l d0,cacrsave
    moveq #9,d1                 ; E | C
    movec d1,cacr
    move.l target,a2
    lea res,a3
    move.l runbuf,a0
    jsr (a0)
    moveq #9,d0
    movec d0,cacr
    move.l cacrsave,d0
    movec d0,cacr
    movem.l (sp)+,d0-d7/a0-a6
    rte

say0:
    moveq #0,d2
    bra.s say1
say:
    move.l #args,d2
say1:
    move.l dosbase,a6
    jmp -954(a6)                ; VPrintf

; a block: \1 1 if a NOP puts the MOVEC across two longwords, \2 the NOPs between the MOVEC and the JSR, \3 0 for the
; control (no MOVEC); a2 T, a3 the results, d1 the CACR value
BLOCK macro
    move.w #$7001,(a2)
    move.w #$4e75,2(a2)
    jsr (a2)
    move.w #$7002,(a2)
    cnop 0,4
    if \1
    nop
    endif
    if \3
    movec d1,cacr
    else
    nop
    nop
    endif
    rept \2
    nop
    endr
    jsr (a2)
    move.l d0,(a3)+
    move.w #$7003,(a2)
    jsr (a2)
    move.l d0,(a3)+
    rts
    endm

; each block starts on a longword (copied to an aligned buffer, its own alignments hold)
    cnop 0,4
b0: BLOCK 0,0,1
    cnop 0,4
b1: BLOCK 0,1,1
    cnop 0,4
b2: BLOCK 0,2,1
    cnop 0,4
b3: BLOCK 0,3,1
    cnop 0,4
b4: BLOCK 1,0,1
    cnop 0,4
b5: BLOCK 1,1,1
    cnop 0,4
b6: BLOCK 1,2,1
    cnop 0,4
b7: BLOCK 1,3,1
    cnop 0,4
b8: BLOCK 0,0,0
    cnop 0,4
b9:
blocks:
    dc.l b0,b1,b1,b2,b2,b3,b3,b4,b4,b5,b5,b6,b6,b7,b7,b8,b8,b9,0,0

dosname:    dc.b 'dos.library',0
n_chip:     dc.b 'chip',0
n_fast:     dc.b 'fast',0
head:       dc.b 'Sondes-Cache 1 (Labo A1200): le cache du 68020 vide par MOVEC, contre le JSR qui suit',10
            dc.b 'bloc 0-3: MOVEC sur un mot long, 0 a 3 NOP; 4-7: a cheval sur deux, 0 a 3 NOP; 8: temoin sans MOVEC',10
            dc.b 'bloc memoire T+  r1 r2',10,0
line:       dc.b '%4ld %-6s %3ld %3ld %3ld',10,0
legend:     dc.b 'r1 2 et r2 2: vidage immediat (BAE, WinUAE, Moira); r2 3: la ligne remplie apres le MOVEC n',39,'est pas restee.',10,0
    even

    section vars,bss
dosbase:    ds.l 1
chipbuf:    ds.l 1
fastbuf:    ds.l 1
runbuf:     ds.l 1
target:     ds.l 1
cacrsave:   ds.l 1
res:        ds.l 2
args:       ds.l 6
