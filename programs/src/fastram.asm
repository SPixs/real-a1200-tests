; fastram.asm: Chrono-FastRAM, what an access costs the A1200's 68020 by where it goes and in what order (6 December
; 2026, for an A1200 and its Blizzard 1220/4). Emulators usually cost every access to a card's Fast RAM the same 4
; clocks, whatever the address before it; a DRAM read in page mode costs less within a row than across rows. Each test below is a loop of 16 accesses
; whose code stays in the instruction cache; the E clock (timer.device's ReadEClock, 709,379 Hz on a PAL machine) times
; it seven times and keeps the least and the most (an interrupt falls into some runs, not into the least). The display's
; DMA (planes, Copper, sprites) is off while it runs, so the chip memory's figures do not depend on the Workbench's
; screen. It runs without the card too (no Fast RAM: those lines say so).
; With the argument FPU, the 68882's series instead (emulators have Motorola's tables, seldom checked on a real
; chip): each instruction 16 times in a loop, and some followed by integer instructions, to see how
; much of the 68882's work the 68020 overlaps.
;   vasmm68k_mot -Fhunkexe -m68020 -m68882 -no-opt -nosym -o ChronoAcces fastram.asm
;   ChronoAcces >Resultats/chrono-fastram.txt
;   ChronoAcces FPU >Resultats/chrono-68882.txt
; Its lines: the test, the accesses (or the 68882's instructions) it made, the least and the most E clock ticks of its
; seven runs.

    section code,code

start:
    ; the series: FPU (the 68882's) if the argument starts with F, else the memories'
.sp:
    cmp.b #' ',(a0)
    bne.s .se
    addq.l #1,a0
    bra.s .sp
.se:
    move.b (a0),d0
    and.b #$df,d0
    cmp.b #'F',d0
    bne.s .mem
    move.w #2,series
.mem:
    move.l 4.w,a6
    move.w $128(a6),d0          ; AttnFlags: a 68881 or 68882
    and.w #$30,d0
    move.w d0,hasfpu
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
    ; the E clock
    lea timername(pc),a0
    moveq #0,d0                 ; UNIT_MICROHZ
    lea timereq,a1
    moveq #0,d1
    jsr -444(a6)                ; OpenDevice
    tst.l d0
    bne.w close_gfx
    move.l timereq+20,timerbase ; io_Device
    ; the memories: 1 MB of Fast RAM (else 256 KB, else none), 72 KB of chip memory
    move.l #$100000,d0
    move.l d0,fastsize
    moveq #5,d1                 ; MEMF_PUBLIC | MEMF_FAST
    jsr -198(a6)                ; AllocMem
    move.l d0,fastbuf
    bne.s .chip
    move.l #$40000,d0
    move.l d0,fastsize
    moveq #5,d1
    jsr -198(a6)
    move.l d0,fastbuf
    bne.s .chip
    clr.l fastsize
.chip:
    move.l #$12000,d0
    moveq #3,d1                 ; MEMF_PUBLIC | MEMF_CHIP
    jsr -198(a6)
    move.l d0,chipbuf
    beq.w free_fast
    ; the code-fetch routine copied into each memory, clear of what the tests write (the chip memory's first 64 KB,
    ; the Fast RAM's up to 128 KB past a test's second address): 4 KB past the chip's 64 KB, the Fast block's last 256
    move.l chipbuf,a1
    add.l #$11000,a1
    move.l a1,codechip
    bsr.w copy_code
    move.l fastbuf,d0
    beq.s .nofc
    add.l fastsize,d0
    sub.l #$100,d0
    move.l d0,a1
    move.l d0,codefast
    bsr.w copy_code
.nofc:
    jsr -636(a6)                ; CacheClearU
    ; the machine to ourselves: no other task, no blit, the display's DMA off
    jsr -132(a6)                ; Forbid
    move.l gfxbase,a6
    jsr -456(a6)                ; OwnBlitter
    jsr -228(a6)                ; WaitBlit
    move.w $dff002,d0           ; DMACONR
    move.w d0,dmasave
    move.w #$01a0,$dff096       ; planes, Copper, sprites off
    bsr.w run_tests
    move.w dmasave,d0
    and.w #$01a0,d0
    or.w #$8000,d0
    move.w d0,$dff096
    move.l gfxbase,a6
    jsr -462(a6)                ; DisownBlitter
    move.l 4.w,a6
    jsr -138(a6)                ; Permit
    bsr.w print_all
    move.l 4.w,a6
    move.l chipbuf,a1
    move.l #$12000,d0
    jsr -210(a6)                ; FreeMem
free_fast:
    move.l 4.w,a6
    move.l fastbuf,d0
    beq.s .nf
    move.l d0,a1
    move.l fastsize,d0
    jsr -210(a6)
.nf:
    lea timereq,a1
    jsr -450(a6)                ; CloseDevice
close_gfx:
    move.l 4.w,a6
    move.l gfxbase,a1
    jsr -414(a6)                ; CloseLibrary
close_dos:
    move.l 4.w,a6
    move.l dosbase,a1
    jsr -414(a6)
quit:
    moveq #0,d0
    rts

copy_code:
    lea code_begin(pc),a0
    move.w #(code_end-code_begin)/2-1,d0
.c: move.w (a0)+,(a1)+
    dbf d0,.c
    rts

; Each test of the table: run seven times, the least and the most kept in results.
run_tests:
    lea tests(pc),a4
    lea results,a3
.next:
    move.l (a4),d0
    beq.w .done
    move.w 14(a4),d0            ; a test of the other series: left out
    and.w #2,d0
    cmp.w series,d0
    beq.s .ours
    moveq #-2,d0
    move.l d0,(a3)+
    move.l d0,(a3)+
    bra.w .skip
.ours:
    tst.w d0
    beq.s .nofpuneed
    tst.w hasfpu
    beq.w .nofast
    fmove.l #0,fpcr
.nofpuneed:
    ; the memory it reads: 1 Fast RAM, 2 chip, 3 the Kickstart, 4 code in Fast RAM, 5 code in chip memory
    move.w 12(a4),d0
    move.l d0,d1
    moveq #0,d2
    cmp.w #1,d0
    beq.s .fast
    cmp.w #4,d0
    beq.s .fast
    cmp.w #2,d0
    beq.s .chipm
    cmp.w #5,d0
    beq.s .chipm
    cmp.w #3,d0
    bne.s .based
    move.l #$f80000,d2
    bra.s .based
.fast:
    move.l fastbuf,d2
    beq.s .nofast
    move.l 16(a4),d0            ; the second address and 128 KB past it inside the block
    add.l #$20000,d0
    cmp.l fastsize,d0
    bls.s .based
.nofast:
    moveq #-1,d0                ; no Fast RAM, or too little: not run
    move.l d0,(a3)+
    move.l d0,(a3)+
    bra.w .skip
.chipm:
    move.l chipbuf,d2
.based:
    move.l d2,base
    move.l (a4),routine
    cmp.w #4,d1
    blt.s .nocode
    move.l codefast,routine     ; the routine's copy in that memory
    cmp.w #4,d1
    beq.s .nocode
    move.l codechip,routine
.nocode:
    ; the instruction cache off for this test?
    btst #0,15(a4)
    beq.s .cache
    move.l 4.w,a6
    moveq #0,d0
    moveq #1,d1                 ; CACRF_EnableI
    jsr -648(a6)                ; CacheControl
    move.l d0,cachesave
.cache:
    move.l #$7fffffff,minv
    clr.l maxv
    moveq #6,d5
.rep:
    tst.w hasfpu
    beq.s .nfi
    fmovem.x fpinit,fp0-fp2
.nfi:
    move.l timerbase,a6
    lea ev1,a0
    jsr -60(a6)                 ; ReadEClock
    move.l d0,efreq
    move.l base,a0
    move.l a0,a1
    add.l 16(a4),a1
    move.w 8(a4),d6
    subq.w #1,d6
    move.l routine,a2
    jsr (a2)
    move.l timerbase,a6
    lea ev2,a0
    jsr -60(a6)
    move.l ev2+4,d0
    sub.l ev1+4,d0
    cmp.l minv,d0
    bhs.s .nmin
    move.l d0,minv
.nmin:
    cmp.l maxv,d0
    bls.s .nmax
    move.l d0,maxv
.nmax:
    dbf d5,.rep
    btst #0,15(a4)
    beq.s .cache2
    move.l 4.w,a6
    move.l cachesave,d0
    moveq #1,d1
    jsr -648(a6)
.cache2:
    move.l minv,(a3)+
    move.l maxv,(a3)+
.skip:
    lea 20(a4),a4
    bra.w .next
.done:
    rts

print_all:
    move.l dosbase,a6
    lea args,a2
    move.l efreq,(a2)
    move.w dmasave,d0
    and.l #$ffff,d0
    move.l d0,4(a2)
    move.l fastbuf,8(a2)
    move.l fastsize,d0
    lsr.l #8,d0
    lsr.l #2,d0
    move.l d0,12(a2)
    move.l chipbuf,16(a2)
    move.l #sermem,20(a2)
    tst.w series
    beq.s .sm
    move.l #serfpu,20(a2)
.sm:
    move.l #head,d1
    move.l a2,d2
    jsr -954(a6)                ; VPrintf
    lea tests(pc),a4
    lea results,a3
.l: move.l (a4),d0
    beq.s .end
    lea args,a2
    move.l 4(a4),(a2)
    moveq #0,d0
    move.w 8(a4),d0
    mulu.w 10(a4),d0
    move.l d0,4(a2)
    move.l (a3)+,8(a2)
    move.l (a3)+,12(a2)
    move.l #line,d1
    move.l 8(a2),d0
    cmp.l #-2,d0
    beq.s .q
    tst.l d0
    bpl.s .p
    move.l #absent,d1
.p: move.l a2,d2
    jsr -954(a6)
.q: lea 20(a4),a4
    bra.s .l
.end:
    rts

; The tests' routines: a0 the memory's base, a1 a second address (a0 + the table's offset), d6 the loop's count less 1.
; Each loop is 16 accesses then a DBF; its code is under 256 bytes, so it stays in the instruction cache.

t_empty:
.l: dbf d6,.l
    rts
t_moveq:
.l: rept 16
    moveq #0,d0
    endr
    dbf d6,.l
    rts
t_rl:
.l: rept 16
    move.l (a0)+,d0
    endr
    dbf d6,.l
    rts
t_rw:
.l: rept 16
    move.w (a0)+,d0
    endr
    dbf d6,.l
    rts
t_rb:
.l: rept 16
    move.b (a0)+,d0
    endr
    dbf d6,.l
    rts
t_wl:
.l: rept 16
    move.l d0,(a0)+
    endr
    dbf d6,.l
    rts
t_ww:
.l: rept 16
    move.w d0,(a0)+
    endr
    dbf d6,.l
    rts
t_rl_odd:                       ; a long at an address 2 past a multiple of 4: two bus cycles
.l: rept 16
    move.l 2(a0),d0
    addq.l #4,a0
    endr
    dbf d6,.l
    rts
t_rl_d16:                       ; the same 16 longs read again and again, 4 bytes apart, the form of the strided tests
.l: move.l 0(a0),d0
    move.l 4(a0),d0
    move.l 8(a0),d0
    move.l 12(a0),d0
    move.l 16(a0),d0
    move.l 20(a0),d0
    move.l 24(a0),d0
    move.l 28(a0),d0
    move.l 32(a0),d0
    move.l 36(a0),d0
    move.l 40(a0),d0
    move.l 44(a0),d0
    move.l 48(a0),d0
    move.l 52(a0),d0
    move.l 56(a0),d0
    move.l 60(a0),d0
    dbf d6,.l
    rts

STRIDE macro
t_stride\1:
.l: move.l 0(a0),d0
    move.l \1*1(a0),d0
    move.l \1*2(a0),d0
    move.l \1*3(a0),d0
    move.l \1*4(a0),d0
    move.l \1*5(a0),d0
    move.l \1*6(a0),d0
    move.l \1*7(a0),d0
    move.l \1*8(a0),d0
    move.l \1*9(a0),d0
    move.l \1*10(a0),d0
    move.l \1*11(a0),d0
    move.l \1*12(a0),d0
    move.l \1*13(a0),d0
    move.l \1*14(a0),d0
    move.l \1*15(a0),d0
    dbf d6,.l
    rts
    endm
    STRIDE 64
    STRIDE 256
    STRIDE 1024
    STRIDE 2048
t_wstride2048:
.l: move.l d0,0(a0)
    move.l d0,2048*1(a0)
    move.l d0,2048*2(a0)
    move.l d0,2048*3(a0)
    move.l d0,2048*4(a0)
    move.l d0,2048*5(a0)
    move.l d0,2048*6(a0)
    move.l d0,2048*7(a0)
    move.l d0,2048*8(a0)
    move.l d0,2048*9(a0)
    move.l d0,2048*10(a0)
    move.l d0,2048*11(a0)
    move.l d0,2048*12(a0)
    move.l d0,2048*13(a0)
    move.l d0,2048*14(a0)
    move.l d0,2048*15(a0)
    dbf d6,.l
    rts
t_pingpong:                     ; (a0) then (a1), 8 times: two rows of the DRAM if a1 is far enough
.l: rept 8
    move.l (a0),d0
    move.l (a1),d0
    endr
    dbf d6,.l
    rts
t_wpingpong:
.l: rept 8
    move.l d0,(a0)
    move.l d0,(a1)
    endr
    dbf d6,.l
    rts
t_copy:                         ; a copy: a read at a0, a write at a1, both moving on
.l: rept 16
    move.l (a0)+,(a1)+
    endr
    dbf d6,.l
    rts
t_cia_a:
.l: rept 16
    move.b $bfe001,d0
    endr
    dbf d6,.l
    rts
t_cia_b:
.l: rept 16
    move.b $bfd000,d0
    endr
    dbf d6,.l
    rts
t_custom:
.l: rept 16
    move.w $dff006,d0
    endr
    dbf d6,.l
    rts

; The 68882's series (fp0 1/3, fp1 0.5, fp2 1 at each run's start).
FPU16 macro
t_\1:
.l: rept 16
    \2
    endr
    dbf d6,.l
    rts
    endm
    FPU16 fnop,<fnop>
    FPU16 fadd,<fadd.x fp1,fp0>
    FPU16 fmul,<fmul.x fp2,fp0>
    FPU16 fdiv,<fdiv.x fp2,fp0>
    FPU16 fsqrt,<fsqrt.x fp1,fp0>
    FPU16 fsin,<fsin.x fp1,fp0>
    FPU16 fetox,<fetox.x fp1,fp0>
    FPU16 fatan,<fatan.x fp1,fp0>
    FPU16 flogn,<flogn.x fp1,fp0>
    FPU16 fmovecr,<fmovecr #$32,fp0>
    FPU16 fmovein,<fmove.x (a0),fp0>
    FPU16 fmoveout,<fmove.x fp0,(a0)>
    FPU16 fmoved,<fmove.d (a0),fp0>
    FPU16 fmoveldn,<fmove.l fp0,d1>
    FPU16 fmovep,<fmove.p fp0,(a0){#17}>
    FPU16 int,<addq.l #1,d1>
t_fmovem:
.l: rept 4
    fmovem.x fp0-fp7,(a0)
    endr
    dbf d6,.l
    rts
t_fadd_int8:
.l: rept 4
    fadd.x fp1,fp0
    rept 8
    addq.l #1,d1
    endr
    endr
    dbf d6,.l
    rts
t_fdiv_int20:
.l: rept 2
    fdiv.x fp2,fp0
    rept 20
    addq.l #1,d1
    endr
    endr
    dbf d6,.l
    rts
t_fsin_int40:
.l: fsin.x fp1,fp0
    rept 40
    addq.l #1,d1
    endr
    dbf d6,.l
    rts

; The code-fetch routine, copied into each memory and run there with the instruction cache off (each long fetched
; from that memory) or on: 64 MOVEQ (2 bytes each), a DBF.
code_begin:
.l: rept 64
    moveq #0,d0
    endr
    dbf d6,.l
    rts
code_end:

; routine, name, iterations, accesses per iteration, memory, flags (1: instruction cache off), the offset of a1
T macro
    dc.l \1,\2
    dc.w \3,\4,\5,\6
    dc.l \7
    endm
tests:
    T t_empty,n_empty,16384,0,0,0,0
    T t_moveq,n_moveq,4096,16,0,0,0
    T t_rl,n_f_rl,1024,16,1,0,0
    T t_rw,n_f_rw,1024,16,1,0,0
    T t_rb,n_f_rb,1024,16,1,0,0
    T t_wl,n_f_wl,1024,16,1,0,0
    T t_ww,n_f_ww,1024,16,1,0,0
    T t_rl_odd,n_f_odd,512,16,1,0,0
    T t_rl_d16,n_f_s4,1024,16,1,0,0
    T t_stride64,n_f_s64,1024,16,1,0,0
    T t_stride256,n_f_s256,1024,16,1,0,0
    T t_stride1024,n_f_s1k,1024,16,1,0,0
    T t_stride2048,n_f_s2k,1024,16,1,0,0
    T t_wstride2048,n_f_ws2k,1024,16,1,0,0
    T t_pingpong,n_f_pp4,1024,16,1,0,4
    T t_pingpong,n_f_pp2k,1024,16,1,0,$800
    T t_pingpong,n_f_pp4k,1024,16,1,0,$1000
    T t_pingpong,n_f_pp8k,1024,16,1,0,$2000
    T t_pingpong,n_f_pp64k,1024,16,1,0,$10000
    T t_pingpong,n_f_pp512k,1024,16,1,0,$80000
    T t_wpingpong,n_f_wpp4,1024,16,1,0,4
    T t_wpingpong,n_f_wpp64k,1024,16,1,0,$10000
    T t_copy,n_f_copy64,1024,32,1,0,64
    T t_copy,n_f_copy512k,1024,32,1,0,$80000
    T t_moveq,n_f_code,1024,64,4,1,0
    T t_moveq,n_f_codec,1024,64,4,0,0
    T t_rl,n_c_rl,1024,16,2,0,0
    T t_rw,n_c_rw,1024,16,2,0,0
    T t_wl,n_c_wl,1024,16,2,0,0
    T t_ww,n_c_ww,1024,16,2,0,0
    T t_moveq,n_c_code,256,64,5,1,0
    T t_rl,n_k_rl,1024,16,3,0,0
    T t_rw,n_k_rw,1024,16,3,0,0
    T t_cia_a,n_cia_a,256,16,0,0,0
    T t_cia_b,n_cia_b,256,16,0,0,0
    T t_custom,n_custom,1024,16,0,0,0
    T t_empty,n_empty,16384,0,0,2,0
    T t_moveq,n_moveq,4096,16,0,2,0
    T t_int,n_int,1024,16,0,2,0
    T t_fnop,n_fnop,1024,16,0,2,0
    T t_fadd,n_fadd,1024,16,0,2,0
    T t_fmul,n_fmul,1024,16,0,2,0
    T t_fdiv,n_fdiv,256,16,0,2,0
    T t_fsqrt,n_fsqrt,256,16,0,2,0
    T t_fsin,n_fsin,64,16,0,2,0
    T t_fetox,n_fetox,64,16,0,2,0
    T t_fatan,n_fatan,64,16,0,2,0
    T t_flogn,n_flogn,64,16,0,2,0
    T t_fmovecr,n_fmovecr,1024,16,0,2,0
    T t_fmovein,n_fmovein,1024,16,1,2,0
    T t_fmoveout,n_fmoveout,1024,16,1,2,0
    T t_fmovein,n_fmoveinc,256,16,2,2,0
    T t_fmoved,n_fmoved,1024,16,1,2,0
    T t_fmoveldn,n_fmoveldn,1024,16,0,2,0
    T t_fmovem,n_fmovem,256,4,1,2,0
    T t_fmovep,n_fmovep,16,16,1,2,0
    T t_fadd_int8,n_fadd8,256,4,0,2,0
    T t_fdiv_int20,n_fdiv20,256,2,0,2,0
    T t_fsin_int40,n_fsin40,64,1,0,2,0
    dc.l 0

n_empty:    dc.b 'boucle vide (DBF seul)',0
n_moveq:    dc.b 'cache: MOVEQ',0
n_f_rl:     dc.b 'fast lecture L suite',0
n_f_rw:     dc.b 'fast lecture W suite',0
n_f_rb:     dc.b 'fast lecture B suite',0
n_f_wl:     dc.b 'fast ecriture L suite',0
n_f_ww:     dc.b 'fast ecriture W suite',0
n_f_odd:    dc.b 'fast lecture L +2',0
n_f_s4:     dc.b 'fast lecture L pas 4',0
n_f_s64:    dc.b 'fast lecture L pas 64',0
n_f_s256:   dc.b 'fast lecture L pas 256',0
n_f_s1k:    dc.b 'fast lecture L pas 1K',0
n_f_s2k:    dc.b 'fast lecture L pas 2K',0
n_f_ws2k:   dc.b 'fast ecriture L pas 2K',0
n_f_pp4:    dc.b 'fast lecture va-et-vient 4',0
n_f_pp2k:   dc.b 'fast lecture va-et-vient 2K',0
n_f_pp4k:   dc.b 'fast lecture va-et-vient 4K',0
n_f_pp8k:   dc.b 'fast lecture va-et-vient 8K',0
n_f_pp64k:  dc.b 'fast lecture va-et-vient 64K',0
n_f_pp512k: dc.b 'fast lecture va-et-vient 512K',0
n_f_wpp4:   dc.b 'fast ecriture va-et-vient 4',0
n_f_wpp64k: dc.b 'fast ecriture va-et-vient 64K',0
n_f_copy64: dc.b 'fast copie a 64',0
n_f_copy512k: dc.b 'fast copie a 512K',0
n_f_code:   dc.b 'fast code sans cache',0
n_f_codec:  dc.b 'fast code avec cache',0
n_c_rl:     dc.b 'chip lecture L suite',0
n_c_rw:     dc.b 'chip lecture W suite',0
n_c_wl:     dc.b 'chip ecriture L suite',0
n_c_ww:     dc.b 'chip ecriture W suite',0
n_c_code:   dc.b 'chip code sans cache',0
n_k_rl:     dc.b 'ROM lecture L suite',0
n_k_rw:     dc.b 'ROM lecture W suite',0
n_cia_a:    dc.b 'CIA-A lecture',0
n_cia_b:    dc.b 'CIA-B lecture',0
n_custom:   dc.b 'VHPOSR lecture',0
n_int:      dc.b 'ADDQ (entier, reference)',0
n_fnop:     dc.b 'FNOP',0
n_fadd:     dc.b 'FADD.X reg',0
n_fmul:     dc.b 'FMUL.X reg',0
n_fdiv:     dc.b 'FDIV.X reg',0
n_fsqrt:    dc.b 'FSQRT.X reg',0
n_fsin:     dc.b 'FSIN.X reg',0
n_fetox:    dc.b 'FETOX.X reg',0
n_fatan:    dc.b 'FATAN.X reg',0
n_flogn:    dc.b 'FLOGN.X reg',0
n_fmovecr:  dc.b 'FMOVECR',0
n_fmovein:  dc.b 'FMOVE.X fast vers reg',0
n_fmoveout: dc.b 'FMOVE.X reg vers fast',0
n_fmoveinc: dc.b 'FMOVE.X chip vers reg',0
n_fmoved:   dc.b 'FMOVE.D fast vers reg',0
n_fmoveldn: dc.b 'FMOVE.L reg vers Dn',0
n_fmovem:   dc.b 'FMOVEM.X 8 reg vers fast',0
n_fmovep:   dc.b 'FMOVE.P reg vers fast',0
n_fadd8:    dc.b 'FADD + 8 ADDQ',0
n_fdiv20:   dc.b 'FDIV + 20 ADDQ',0
n_fsin40:   dc.b 'FSIN + 40 ADDQ',0
dosname:    dc.b 'dos.library',0
gfxname:    dc.b 'graphics.library',0
timername:  dc.b 'timer.device',0
head:       dc.b 'Chrono-Acces 1 (Labo A1200)',10
            dc.b 'horloge E %ld Hz, DMACON $%04lx, Fast $%08lx (%ld Ko), chip $%08lx, serie %s',10
            dc.b 'test                            acces   tics min   max',10,0
line:       dc.b '%-30s %6ld %9ld %6ld',10,0
absent:     dc.b '%-30s absent (pas de Fast RAM ou de 68882)',10,0
sermem:     dc.b 'memoires',0
serfpu:     dc.b '68882',0
    even

    section data,data
fpinit:     dc.l $3ffd0000,$aaaaaaaa,$aaaaaaab  ; 1/3
            dc.l $3ffe0000,$80000000,0          ; 0.5
            dc.l $3fff0000,$80000000,0          ; 1

    section vars,bss
series:     ds.w 1
hasfpu:     ds.w 1
dosbase:    ds.l 1
gfxbase:    ds.l 1
timerbase:  ds.l 1
timereq:    ds.b 40
fastbuf:    ds.l 1
fastsize:   ds.l 1
chipbuf:    ds.l 1
codefast:   ds.l 1
codechip:   ds.l 1
dmasave:    ds.w 1
    even
cachesave:  ds.l 1
base:       ds.l 1
routine:    ds.l 1
minv:       ds.l 1
maxv:       ds.l 1
efreq:      ds.l 1
ev1:        ds.l 2
ev2:        ds.l 2
args:       ds.l 8
results:    ds.l 2*64
