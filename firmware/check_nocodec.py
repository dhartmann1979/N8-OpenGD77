#!/usr/bin/env python3
"""Prueft, dass die Codec-Bereiche eines N8-OpenGD77-Images nur Nullen enthalten.

Hintergrund: Der AMBE-Codec stammt aus der offiziellen Radioddity-Firmware und
darf weder ins Repository noch in Releases. Die Bereiche entsprechen den
Offsets der entschluesselten Firmware 3.1.1 (Image-Basis 0x4000).
"""
import sys

CODEC_RANGES = [(0x0400, 0x4000), (0x4C000, 0x77000)]
# Experimenteller Stand von 2023 (Spender GD-77 V4.3.6): Flash 0x4400 (16 KiB) und 0x54000 (163984 B)
CODEC_RANGES_NEXT = [(0x0400, 0x4400), (0x50000, 0x50000 + 163984)]


def main(path: str) -> int:
    data = open(path, "rb").read()
    ranges = CODEC_RANGES_NEXT if "-NEXT-" in path else CODEC_RANGES
    if len(data) < ranges[-1][1]:
        print(f"{path}: Image zu klein ({len(data):#x} Bytes)", file=sys.stderr)
        return 1
    for start, end in ranges:
        if any(data[start:end]):
            print(f"{path}: Codec-Bereich {start:#x}-{end:#x} ist nicht leer!", file=sys.stderr)
            return 1
    print(f"{path}: ok, keine Codec-Daten enthalten")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]) if len(sys.argv) == 2 else 2)
