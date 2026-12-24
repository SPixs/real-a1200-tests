#!/bin/sh
# build.sh OUTDIR: every program and disk from the sources. Needs vasmm68k_mot and Python 3.
set -e
here=$(cd "$(dirname "$0")" && pwd); out=${1:?build.sh OUTDIR}; mkdir -p "$out/bin" "$out/disks" "$out/fpucap"; out=$(cd "$out" && pwd); cd "$here/src"
asm() { vasmm68k_mot -Fhunkexe -m68020 -no-opt -nosym -quiet "$@"; }
asm -m68882 -o "$out/bin/ChronoAcces" fastram.asm
for p in Puces Course TAS Collisions Cache Disque Lionheart; do asm -o "$out/bin/Sondes$p" "sondes_$(echo $p | tr A-Z a-z).asm"; done
python3 make_ecarts.py "$out/ecarts.asm" && asm -m68882 -o "$out/bin/ChronoEcarts" "$out/ecarts.asm"
python3 make_ecarts2.py "$out/ecarts2.asm" && asm -m68882 -o "$out/bin/ChronoEcarts2" "$out/ecarts2.asm"
python3 make_ecarts3.py "$out/ecarts3.asm" && asm -m68882 -o "$out/bin/ChronoEcarts3" "$out/ecarts3.asm"
python3 -I fpucap.py build "$out/fpucap" && asm -m68882 -I "$out/fpucap" -o "$out/bin/Capture68882" fpucap.asm
for d in points loops shifts align; do python3 screen_chronos/build_disk.py cpu020_$d "$out/disks/cpu020_$d.adf"; done
