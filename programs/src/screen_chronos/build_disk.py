"""build_disk.py: one self-booting disk from its source.   python3 build_disk.py cpu020_points [OUT.adf]     (needs vasmm68k_mot)"""
import os
import struct
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))


def vasm(source, out, *defs):
    subprocess.run(["vasmm68k_mot", "-Fbin", "-m68020", "-no-opt", "-quiet", "-I" + HERE, *defs, "-o", out,
                    os.path.join(HERE, source)], check=True)
    return open(out, "rb").read()


def checksum(block):
    total = 0
    for (v,) in struct.iter_unpack(">I", block):
        total += v
        if total > 0xFFFFFFFF:
            total = (total & 0xFFFFFFFF) + 1
    return ~total & 0xFFFFFFFF


def main():
    name = sys.argv[1]
    target = sys.argv[2] if len(sys.argv) > 2 else name + ".adf"
    with tempfile.TemporaryDirectory() as work:
        prog = vasm(name + ".asm", os.path.join(work, "prog"))
        boot = vasm("boot.asm", os.path.join(work, "boot"), "-DLOADSIZE=%d" % ((len(prog) + 511) // 512 * 512))
    block = bytearray(1024)
    block[:len(boot)] = boot
    struct.pack_into(">I", block, 4, checksum(bytes(block)))
    disk = bytearray(901120)
    disk[:1024] = block
    disk[1024:1024 + len(prog)] = prog
    open(target, "wb").write(disk)


if __name__ == "__main__":
    main()
