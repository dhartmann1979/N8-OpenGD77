#!/usr/bin/env python3
"""Prueft, dass ein OpenN8-Image keinen AMBE-Codec enthaelt.

Der Codec stammt aus Hersteller-Firmware und darf weder ins Repository noch in Releases.
- STM32 (RT3S, DM-1701, N8-GD-88-Basis): das Image muss vor 0x080C0000 enden (Sektoren 10/11 = Codec-Bereich
  bleiben frei) und darf keinen Codec-Deskriptor ("DESC" an 0x080FFF80) enthalten.
- MK22 (GD-77, GD-77S, DM-1801/A, RD-5R): Bereiche 0x0400-0x4400 und 0x50000+163984 B muessen 0x00 sein
  (Layout der Spender-Firmware GD-77 4.3.6).
"""
import os
import sys

MK22 = {"GD77", "GD77s", "DM1801", "DM1801A", "RD5R"}
MK22_RANGES = [(0x0400, 0x4400), (0x50000, 0x50000 + 163984)]


def main(path: str) -> int:
    data = open(path, "rb").read()
    radio = os.path.basename(path).removeprefix("OpenN8-").removesuffix("-nocodec.bin")
    if radio not in MK22:
        if len(data) > 0x080C0000 - 0x0800C000:
            print(f"{path}: Image reicht in den Codec-Bereich ({len(data):#x} Bytes)", file=sys.stderr)
            return 1
        print(f"{path}: ok, endet vor dem Codec-Bereich")
        return 0
    ranges, fill = MK22_RANGES, 0x00
    if len(data) < ranges[-1][1]:
        print(f"{path}: Image zu klein ({len(data):#x} Bytes)", file=sys.stderr)
        return 1
    for start, end in ranges:
        if data[start:end] != bytes([fill]) * (end - start):
            print(f"{path}: Codec-Bereich {start:#x}-{end:#x} ist nicht leer!", file=sys.stderr)
            return 1
    print(f"{path}: ok, keine Codec-Daten enthalten")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]) if len(sys.argv) == 2 else 2)
