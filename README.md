# What a real Amiga 1200 answers

Small test programs, and what one real Amiga 1200 answered to them, for people who write or tune Amiga emulators. The same
machine was measured twice: as Commodore sold it, and with its accelerator card.

They were written to tune BAE, an Amiga emulator of mine, against my own machine. They hold for any emulator, so here they are.

Everything here can be run again: the sources, the programs, bootable disks for four of them, the raw files the Amiga wrote,
tables, photos of the screen, and a script that compares your emulator with the real machine.

## The machine

| | |
|---|---|
| Computer | Amiga 1200, PAL, 2 MB of chip memory |
| Chips | Alice $23, Lisa $F8 |
| System | Kickstart 39.106 (3.0), Workbench 40.42, started from a CompactFlash card |
| `bare` | the 68EC020 of the motherboard, 14.19 MHz, no Fast RAM |
| `blizzard` | Blizzard 1220/4: 68EC020 at 28.38 MHz, 4 MB of Fast RAM, 68882 at 32 MHz |
| Monitor | a Sony Trinitron, photographed with a phone |
| Dates | 23 and 24 December 2026 (the Amiga's own clock says January 2011) |

For the `bare` runs the card stayed in the machine, switched off by its DISABLE jumper. Its 68882 still shows up in the system's
flags. **It is one machine**: another A1200, or another card, may differ. If you have one, runs from it are welcome.

## Compare your emulator in two minutes

1. Copy `programs/bin/ChronoEcarts` to an Amiga disk or a shared folder.
2. Run it in your emulator, set as the machine above: `ChronoEcarts >ram:mine.txt` (about 30 seconds).
3. `python3 tools/compare.py results/bare/51-chrono-loops-1.txt mine.txt`

The script lists the loops your emulator gets wrong, in processor clocks a turn.

## What is measured

| Program | What it asks | Results |
|---|---|---|
| `ChronoEcarts` | 151 small loops, 123 without the card: branches by their place, instructions, accesses followed by integer work | `51`, `43` |
| `ChronoEcarts2` | 309 more: writes with work beside them, calls, MUL and DIV by operand, code out of the cache | `61`, `63` |
| `ChronoEcarts3` | 564 more: random loops, addressing modes, displays and blits alongside | results to come |
| `ChronoAcces` | reads and writes of chip memory, Fast RAM, ROM, CIAs, custom chips | `49`, `08` |
| `ChronoAcces FPU` | the 68882's instructions, alone and beside integer code | `09` |
| `disks/cpu020_*.adf` | four self-booting disks that draw their values on the screen | `photos/chronos`, `results/tables/screen_chronos.csv` |
| `SondesCollisions` | which points Lisa compares for CLXDAT, in three resolutions | `48`, `35` |
| `SondesCourse` | the processor's writes racing the Blitter's reads | `46`, `33` |
| `SondesTAS` | TAS on a write-only register and on chip memory | `47`, `34` |
| `SondesCache` | when a cleared instruction cache really is clear | `45`, `32` |
| `SondesPuces` | COPJMP read, write-only registers read, mirrors of the address space, lines a frame | `60`, `10` |
| `SondesLionheart` | display window, sprites moved along a line, bitplane pointer written late, interrupt delay | `50`, `42` |
| `SondesDisque` | how long WORDEQUAL stays set as a sync word passes | `36` |
| `Capture68882` | 117,512 results of the 68882, bit for bit, and 162 probes of its exceptions and frames | `11`, `68882_inputs` |

The numbers are the trials' numbers, first `bare`, then `blizzard`. `SondesDisque`, `ChronoAcces FPU` and the 68882 capture ran
only with the card.

## Reading the results

- `results/bare`, `results/blizzard`: the files as the Amiga wrote them. The programs speak French; every report starts with a
  line that names its columns, and each source explains them in English.
- `results/tables/timings.csv`: every timed loop, its name in English, and the code of a turn when a loop has its own.
  `cpu_clocks_each` is the least time divided by the turns (or by the accesses), loop included.
- In a loop's name: `off` means the instruction cache is off. `+0` or `+2` is where the branch starts, on a multiple of 4 or 2
  past it. `>0` or `>2` is the same for its target. The other loops run from the cache.
- A loop that needs Fast RAM is not run without the card: 28 of `ChronoEcarts`' 151, 24 of `ChronoAcces`' 36. The file says `absent`.
- **Each loop runs seven times**, timed by the E clock (709,379 Hz); the file has the least and the most. Use the least: an
  interrupt of the system falls into some of the seven runs.
- **Known limit**: in `ChronoEcarts` and `ChronoEcarts2` a row over about 14,187 ticks lasts more than a frame, so even its least
  time holds a vertical blank interrupt. This concerns the long MUL and DIV rows.
- The screen disks draw 16-bit values as bars, two values a row, the highest bit first. `screen_chronos.csv` has them all, in
  colour clocks, as read from the photos.

## The photos

`photos/chronos` are the four screen disks, run twice in each state. `photos/vamigats` shows 14 tests of
[vAmigaTS](https://github.com/dirkwhoffmann/vAmigaTS) on this A1200 **with the Blizzard**: they are not a stock A1200's pictures.
Those tests are not included here; take them from their own repository.

How they were made from the phone's photos, by one program and the same way for all:

- **Shape.** One curved tube is fitted to the 41 photos at once, with a place of the camera for each, so that scanlines come out
  level and columns upright. What remains is about one point in 720. The glass's own rounded edge is left visible.
- **Light.** The room's light on the glass is taken off, then the brightest points are brought to white. Faint details close to
  black are lost, and the colours are the phone's: do not measure them.
- **Size.** 1920 x 1440 for all. The 33 photos with the Blizzard come from the phone's full-size files; the 8 without it (`bare`) from
  smaller copies, the only ones left.

Where several photos have the same name and a number, the picture was moving.

## Before you run them on a real Amiga

Several programs take the whole machine for up to half a minute, with the screen dark. On this A1200 the mouse no longer
answered after `SondesPuces`; its results were already written, and a reset was enough. The four disks never give the machine
back: reset when you have read them.

## Building

`programs/build.sh OUTDIR` builds every program and every disk, byte for byte as they are here. It needs Python 3 and
[vasm](http://sun.hasenbraten.de/vasm/) in its Motorola syntax (`vasmm68k_mot`). `make_ecarts*.py` write the sources of the three
long programs, `fpucap.py` the operations and inputs of the 68882's.

## Licence and credit

By **SPixs**. The programs, sources and scripts are under the [MIT licence](LICENSE). The measurements, tables and photos are under
[CC BY 4.0](LICENSE-DATA.md): use them as you like, and say where they come from.

The letters the four screen disks draw (`programs/src/screen_chronos/cpu020_font.i`, and so the disks themselves) are made from DejaVu Sans
Mono Bold, under its own free licence: [LICENSE-FONT.txt](LICENSE-FONT.txt).
