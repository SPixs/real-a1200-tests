; fpucap.asm: Capture-68882, the 68882's own answers written to a file (6 December 2026, for an A1200 and its
; Blizzard 1220/4's 68882). WinUAE's tester says only whether an answer differs from WinUAE's softfloat, and keeps 10
; differences a group; this keeps every answer, so that an emulator's run of the same file and the real chip's can be compared
; record by record (fpucap.py compare). Then its probes: an instruction or a few under caught exception vectors, in
; supervisor mode, recording the exceptions taken, their stacked frames, the registers, FPSR, FPIAR and the 68882's
; FSAVE frames (the exceptions' traps, undefined command words, transfers a register cannot hold).
;   python3 -I fpucap.py build DIR      (fpucap_ops.s, fpucap_probes.s, capture.in)
;   vasmm68k_mot -Fhunkexe -m68020 -m68882 -no-opt -nosym -I DIR -o Capture68882 fpucap.asm
;   Capture68882 capture.in capture.bin sondes.bin
; An input record (40 bytes): the operation (word), 0 (word), FPCR, d0, the source (12 bytes), the destination
; (12 bytes, loaded into fp0 by FMOVEM: as it is), 4 bytes unused. An output record (32 bytes): fp0 as FMOVEM writes
; it (or what the operation wrote), fp1 (FSINCOS's cosine), FPSR, d0.

REC_IN equ 40
REC_OUT equ 32
CHUNK equ 2048
REC_PROBE equ 768

    section code,code

start:
    ; the arguments: three names
    lea names,a2
    moveq #2,d2
.arg:
    cmp.b #' ',(a0)
    bne.s .tok
    addq.l #1,a0
    bra.s .arg
.tok:
    move.l a0,(a2)+
.ch:
    move.b (a0)+,d1
    cmp.b #' ',d1
    bhi.s .ch
    clr.b -1(a0)
    cmp.b #' ',d1
    bne.s .last
    dbf d2,.arg
    bra.s .args
.last:
    subq.w #1,d2                ; fewer than three names
    bpl.w usage
.args:
    move.l 4.w,a6
    lea dosname(pc),a1
    moveq #36,d0
    jsr -552(a6)                ; OpenLibrary
    move.l d0,dosbase
    beq.w quit
    move.w $128(a6),d0          ; AttnFlags: a 68881 or a 68882?
    and.w #$30,d0
    bne.s .fpu
    move.l #nofpu,d1
    bsr.w print0
    bra.w close_dos
.fpu:
    ; an exception of the task (a line F from an emulator, say) is noted in the record instead of ending the program
    sub.l a1,a1
    jsr -294(a6)                ; FindTask(NULL)
    move.l d0,a0
    move.l 50(a0),oldtrap       ; tc_TrapCode
    move.l #trapcode,50(a0)
    move.l #CHUNK*REC_IN+CHUNK*REC_OUT,d0
    moveq #1,d1                 ; MEMF_PUBLIC
    jsr -198(a6)                ; AllocMem
    move.l d0,inbuf
    beq.w close_dos
    add.l #CHUNK*REC_IN,d0
    move.l d0,outbuf
    move.l #REC_PROBE,d0
    moveq #1,d1
    jsr -198(a6)
    move.l d0,probebuf
    beq.w free_bufs
    move.l #hello,d1
    bsr.w print0
    move.l dosbase,a6
    move.l names,d1
    move.l #1005,d2             ; MODE_OLDFILE
    jsr -30(a6)                 ; Open
    move.l d0,infh
    beq.w cantopen
    move.l names+4,d1
    move.l #1006,d2             ; MODE_NEWFILE
    jsr -30(a6)
    move.l d0,outfh
    beq.w cantopen
.chunk:
    move.l dosbase,a6
    move.l infh,d1
    move.l inbuf,d2
    move.l #CHUNK*REC_IN,d3
    jsr -42(a6)                 ; Read
    tst.l d0
    ble.s .eof
    divu.w #REC_IN,d0           ; (at most CHUNK * REC_IN = 81920 bytes: the quotient fits a word)
    and.l #$ffff,d0
    beq.s .eof
    move.l d0,d6
    add.l d6,total
    move.l inbuf,a2
    move.l outbuf,a3
    move.l d6,d7
    subq.l #1,d7
.rec:
    bsr.w one
    lea REC_IN(a2),a2
    lea REC_OUT(a3),a3
    dbf d7,.rec
    move.l dosbase,a6
    move.l outfh,d1
    move.l outbuf,d2
    move.l d6,d3
    mulu.w #REC_OUT,d3
    jsr -48(a6)                 ; Write
    bra.s .chunk
.eof:
    move.l outfh,d1
    jsr -36(a6)                 ; Close
    clr.l outfh
    move.l infh,d1
    jsr -36(a6)
    clr.l infh
    lea args,a0
    move.l total,(a0)
    move.l #done1,d1
    move.l a0,d2
    move.l dosbase,a6
    jsr -954(a6)                ; VPrintf
    bsr.w probes
    lea args,a0
    move.l #NPROBES,(a0)
    move.l #done2,d1
    move.l a0,d2
    move.l dosbase,a6
    jsr -954(a6)
    bra.s free_probe
cantopen:
    move.l #noopen,d1
    bsr.w print0
    move.l dosbase,a6
    move.l infh,d1
    beq.s .n1
    jsr -36(a6)
.n1:
free_probe:
    move.l 4.w,a6
    move.l probebuf,a1
    move.l #REC_PROBE,d0
    jsr -210(a6)                ; FreeMem
free_bufs:
    move.l 4.w,a6
    move.l inbuf,a1
    move.l #CHUNK*REC_IN+CHUNK*REC_OUT,d0
    jsr -210(a6)
close_dos:
    move.l 4.w,a6
    move.l oldtrap,d0
    beq.s .nt
    move.l d0,-(sp)
    sub.l a1,a1
    jsr -294(a6)
    move.l d0,a0
    move.l (sp)+,50(a0)
.nt:
    move.l dosbase,a1
    jsr -414(a6)                ; CloseLibrary
quit:
    moveq #0,d0
    rts
usage:
    moveq #20,d0
    rts

print0:                         ; d1: a text without arguments
    move.l dosbase,a6
    moveq #0,d2
    jmp -954(a6)

; One record: a2 the input, a3 the output.
one:
    clr.l (a3)
    clr.l 4(a3)
    clr.l 8(a3)
    clr.l 12(a3)
    clr.l 16(a3)
    clr.l 20(a3)
    moveq #0,d0
    move.w (a2),d0
    cmp.w #NOPS,d0
    blo.s .ok
    moveq #-1,d0
    move.l d0,24(a3)
    rts
.ok:
    lea optable,a4
    move.l (a4,d0.l*4),a4
    fmove.l #0,fpcr
    fmovem.x 24(a2),fp0
    fmovem.x zero,fp1
    fmove.l 4(a2),fpcr
    fmove.l #0,fpsr
    lea 12(a2),a0
    move.l a3,a1
    move.l 8(a2),d0
    moveq #1,d1
    move.l sp,usersp
    jsr (a4)
    fmove.l fpsr,24(a3)
    move.l d0,28(a3)
    fmove.l #0,fpcr
    btst #0,d1
    beq.s .n0
    fmovem.x fp0,(a3)
.n0:
    btst #1,d1
    beq.s .n1
    fmovem.x fp1,12(a3)
.n1:
    rts
recover:                        ; back from trapcode in user mode: the record says which exception
    move.l usersp,sp
    move.l trapnum,d0
    or.l #$ee000000,d0
    move.l d0,24(a3)
    fmove.l #0,fpcr
    rts

; The task's trap handler (supervisor mode, the trap's number on the exception's frame): the frame dropped, a
; four-word frame made to return in user mode to recover.
trapcode:
    move.l (sp)+,trapnum
    move.l d0,savd0
    move.w 6(sp),d0             ; the format
    lsr.w #8,d0
    lsr.w #4,d0
    move.b fsizes(pc,d0.w),d0
    ext.w d0
    lea (sp,d0.w),sp
    move.w #0,-(sp)             ; format 0
    pea recover
    move.w #0,-(sp)             ; user mode, no interrupt masked
    move.l savd0,d0
    rte
fsizes:     dc.b 8,8,12,8,8,8,8,8,8,20,32,92,8,8,8,8

; The probes: each under Supervisor(), its record then added to the file (opened and closed each time: whatever
; happens next, what was written stays).
probes:
    move.l dosbase,a6
    move.l names+8,d1
    move.l #1006,d2
    jsr -30(a6)
    move.l d0,d1
    beq.w .out
    jsr -36(a6)
    lea probetable,a4
    moveq #0,d5
.next:
    move.l (a4)+,d0
    beq.w .out
    move.l d0,probeaddr
    move.l probebuf,a0
    move.w #REC_PROBE/4-1,d1
.clr:
    clr.l (a0)+
    dbf d1,.clr
    move.l probebuf,a0
    move.w d5,(a0)
    move.l d0,632(a0)
    move.l a4,-(sp)
    move.l d5,-(sp)
    move.l 4.w,a6
    lea probe_one(pc),a5
    jsr -30(a6)                 ; Supervisor
    move.l dosbase,a6
    move.l names+8,d1
    move.l #1004,d2             ; MODE_OLDFILE, to add to it
    jsr -30(a6)
    move.l d0,d4
    beq.s .skip
    move.l d4,d1
    moveq #0,d2
    moveq #1,d3                 ; OFFSET_END
    jsr -66(a6)                 ; Seek
    move.l d4,d1
    move.l probebuf,d2
    move.l #REC_PROBE,d3
    jsr -48(a6)
    move.l d4,d1
    jsr -36(a6)
.skip:
    move.l (sp)+,d5
    move.l (sp)+,a4
    addq.l #1,d5
    bra.s .next
.out:
    rts

; In supervisor mode: the vectors caught, the FPU set, the probe run; then FSAVE (frame A), FRESTORE of it, FPSR, FPIAR,
; fp0-fp1, FSAVE (frame B), and the FPU reset (a null frame); the vectors given back.
probe_one:
    ori.w #$0700,sr
    movem.l d0-d7/a0-a6,-(sp)
    movec vbr,a0
    move.l a0,vbrsave
    lea vecsave,a1
    move.l a0,a2
    moveq #63,d0
.sv:
    move.l (a2)+,(a1)+
    dbf d0,.sv
    lea handler(pc),a1
    lea caught(pc),a2
.in:
    move.w (a2)+,d0
    bmi.s .ind
    move.l a1,(a0,d0.w*4)
    bra.s .in
.ind:
    move.l probebuf,a3
    move.l a3,recptr
    move.l vbrsave,640(a3)
    move.l #dataarea,636(a3)
    frestore nullframe
    fmove.l #0,fpcr
    fmove.l #0,fpsr
    fmovem.x initfp,fp0-fp7
    movem.l initd,d0-d7
    lea dataarea,a0
    move.l probeaddr,a2
    move.l sp,resumesp
    move.l #.r1,resumeaddr
    jsr (a2)
.r1:
    move.l resumesp,sp
    move.l recptr,a3
    movem.l d0-d7,132(a3)
    move.l #.r2,resumeaddr
    lea 164(a3),a1
    fsave (a1)
.r2:
    move.l resumesp,sp
    move.l recptr,a3
    move.l #.r3,resumeaddr
    lea 164(a3),a1
    frestore (a1)
.r3:
    move.l resumesp,sp
    move.l recptr,a3
    move.l #.r4,resumeaddr
    fmove.l fpsr,380(a3)
.r4:
    move.l resumesp,sp
    move.l recptr,a3
    move.l #.r5,resumeaddr
    fmove.l fpiar,384(a3)
.r5:
    move.l resumesp,sp
    move.l recptr,a3
    move.l #.r6,resumeaddr
    fmovem.x fp0-fp1,388(a3)
.r6:
    move.l resumesp,sp
    move.l recptr,a3
    move.l #.r7,resumeaddr
    lea 416(a3),a1
    fsave (a1)
.r7:
    move.l resumesp,sp
    move.l #.r8,resumeaddr
    frestore nullframe
.r8:
    move.l resumesp,sp
    move.l vbrsave,a0
    lea vecsave,a1
    moveq #63,d0
.rs:
    move.l (a1)+,(a0)+
    dbf d0,.rs
    movem.l (sp)+,d0-d7/a0-a6
    rte

; The vectors caught: bus and address errors, illegal, CHK/TRAPcc, privilege, lines A and F, the coprocessor's protocol
; violation, a format error, the 68882's seven.
caught:
    dc.w 2,3,4,6,7,8,10,11,13,14,48,49,50,51,52,53,54,-1

; An exception: its first 32 bytes of frame into the record (up to 4), the data registers as they were, and on to the
; resume point with the stack as it was before.
handler:
    movem.l d0-d7,excregs
    move.l recptr,a0
    move.w 2(a0),d0
    cmp.w #4,d0
    bhs.s .full
    addq.w #1,2(a0)
    lsl.w #5,d0
    lea 4(a0,d0.w),a1
    move.l sp,a0
    moveq #7,d1
.c: move.l (a0)+,(a1)+
    dbf d1,.c
.full:
    move.l resumesp,sp
    movem.l excregs,d0-d7
    move.l resumeaddr,-(sp)
    rts

    include "fpucap_ops.s"
    include "fpucap_probes.s"

dosname:    dc.b 'dos.library',0
nofpu:      dc.b 'Capture-68882: pas de coprocesseur 68881/68882 sur cette machine.',10,0
noopen:     dc.b 'Capture-68882: un fichier ne s',39,'ouvre pas.',10,0
hello:      dc.b 'Capture-68882: calculs en cours...',10,0
done1:      dc.b 'Capture-68882: %ld calculs ecrits.',10,0
done2:      dc.b 'Capture-68882: %ld sondes ecrites. Fin.',10,0
    even

    section data,data
zero:       dc.l 0,0,0
big:        dc.l $7ffe0000,$ffffffff,$ffffffff
tiny:       dc.l $00010000,$80000000,$00000000
snan:       dc.l $7fff0000,$a0000000,$00000000
qnan:       dc.l $7fff0000,$c0000000,$00000000
pk01:       dc.l $40010001,0,0                  ; 0.1 as packed decimal (1E-1): inexact in binary
nullframe:  dc.l 0
initfp:     dc.l $3ffd0000,$aaaaaaaa,$aaaaaaab  ; fp0 1/3
            dc.l $3fff0000,$c0000000,0          ; fp1 1.5
            dc.l $40000000,$90000000,0          ; fp2 2.25
            dc.l $c0000000,$c0000000,0          ; fp3 -3
            dc.l $40010000,$90000000,0          ; fp4 4.5
            dc.l $40010000,$b0000000,0          ; fp5 5.5
            dc.l $40010000,$d0000000,0          ; fp6 6.5
            dc.l $40010000,$f0000000,0          ; fp7 7.5
initd:      dc.l 0,$11111111,$12345678,$deadbeef,17,$55555555,0,0
dataarea:   dc.l $00000001,$50000000,0,0,0,0,0,0 ; 1.5 as packed decimal, then zeros

    section vars,bss
dosbase:    ds.l 1
names:      ds.l 3
inbuf:      ds.l 1
outbuf:     ds.l 1
probebuf:   ds.l 1
infh:       ds.l 1
outfh:      ds.l 1
total:      ds.l 1
args:       ds.l 4
probeaddr:  ds.l 1
oldtrap:    ds.l 1
usersp:     ds.l 1
trapnum:    ds.l 1
savd0:      ds.l 1
recptr:     ds.l 1
resumesp:   ds.l 1
resumeaddr: ds.l 1
vbrsave:    ds.l 1
vecsave:    ds.l 64
excregs:    ds.l 8
scratch:    ds.l 4
