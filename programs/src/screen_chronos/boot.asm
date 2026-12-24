; The disks' boot block (vasmm68k_mot):
; loads LOADSIZE bytes of the disk from byte 1024 into 192 KB of chip memory, stops the drive's motor, jumps there.
    ifnd LOADSIZE
LOADSIZE equ 8192
    endif
    dc.b 'DOS',0
    dc.l 0
    dc.l 880
boot:
    move.l a1,a2
    move.l #$30000,d0
    moveq #2,d1
    jsr -198(a6)
    tst.l d0
    beq.s nomem
    move.l d0,a3
    move.l a2,a1
    move.w #2,28(a1)
    move.l #LOADSIZE,36(a1)
    move.l a3,40(a1)
    move.l #1024,44(a1)
    jsr -456(a6)
    move.l a2,a1
    move.w #9,28(a1)
    clr.l 36(a1)
    jsr -456(a6)
    jmp (a3)
nomem:
    moveq #-1,d0
    rts
