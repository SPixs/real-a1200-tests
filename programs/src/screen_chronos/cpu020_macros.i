; cpu020_macros.i: what cpu020_points.asm and cpu020_loops.asm share before their code (written for this project,
; 27 November 2026): the places of the values, the scratch memory and the screen; UNIT and LOOPUNIT (a block and
; its caller in a region of 256 bytes, the block in the first half), CALLER (the caller first, the block written
; after it in the second half, ending at its label NAME_end).

RES     equ $4000           ; the values, from the program's start
SCRATCH equ $4800           ; a0
SCREEN  equ $28000
LABEL   equ $5000           ; the label Launch leaves ('LABL', a word: its length, its text), drawn after the values
LABELY  equ 192             ; the screen's line where the label starts

; UNIT count,<instruction>,cacr,warm,dma
UNIT macro
    cnop 0,256
    bra.w .c\@
.b\@:
    rept \1
    \2
    endr
    rts
    cnop 0,128
.c\@:
    ifne .c\@-.b\@-124
    fail "a block longer than its half region"
    endif
    move.l #\3,d0
    movec d0,cacr
    ifne \5
    bsr dmaon
    endif
    bsr top
    ifne \4
    moveq #1,d1
    move.l #1000,d0
    bsr .b\@
    endif
    moveq #1,d1
    move.l #1000,d0
    cnop 0,16
    move.l 4(a5),d6
    bsr .b\@
    move.l 4(a5),d7
    bsr stash
    ifne \5
    move.w #$0100,$96(a5)
    endif
    endm

; LOOPUNIT count,cacr,warm: moveq #count-1,d2 and a dbf on itself
LOOPUNIT macro
    cnop 0,256
    bra.w .c\@
.b\@:
    moveq #\1-1,d2
.l\@:
    dbf d2,.l\@
    rts
    cnop 0,128
.c\@:
    move.l #\2,d0
    movec d0,cacr
    bsr top
    ifne \3
    bsr .b\@
    endif
    moveq #1,d1
    move.l #1000,d0
    cnop 0,16
    move.l 4(a5),d6
    bsr .b\@
    move.l 4(a5),d7
    bsr stash
    endm

; CALLER block,cacr,warm,dma: the caller in a region's first half, the block (written after it, from offset 128 to
; the label block_end) in its second; the flow goes on after block_end
CALLER macro
    cnop 0,256
\1_r:
    move.l #\2,d0
    movec d0,cacr
    ifne \4
    bsr dmaon
    endif
    bsr top
    ifne \3
    moveq #1,d1
    move.l #1000,d0
    moveq #27,d2
    bsr \1
    endif
    moveq #1,d1
    move.l #1000,d0
    moveq #27,d2
    cnop 0,16
    move.l 4(a5),d6
    bsr \1
    move.l 4(a5),d7
    bsr stash
    ifne \4
    move.w #$0100,$96(a5)
    endif
    bra.w \1_end
    cnop 0,128
\1:
    ifne \1-\1_r-128
    fail "a caller longer than its half region"
    endif
    endm
