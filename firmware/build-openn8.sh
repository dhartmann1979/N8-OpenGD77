#!/usr/bin/env bash
# OpenN8 – Firmware-Build fuer die STM32-Geraete auf Basis von OpenGD77 (Quellstand R20260131)
# Aufruf: firmware/build-openn8.sh [RT3S|RT3S-10W|DM1701|all]
# Ergebnis: dist/firmware/OpenN8-<Geraet>-nocodec.bin (+ .elf, .map)
#
# Das Image enthaelt KEINEN AMBE-Codec (Bereich 0x6937C..0xB1F2C ist 0xFF). Der N8-CPS
# setzt ihn beim Flashen lokal aus der offiziellen TYT-MD-9600-Firmware v26.45 ein.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/firmware/openn8/src"
DIST="$ROOT/dist/firmware"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
ALL=(RT3S RT3S-10W DM1701)
TARGETS=("$@")
[[ ${#TARGETS[@]} -eq 0 || "${TARGETS[0]}" == "all" ]] && TARGETS=("${ALL[@]}")

command -v arm-none-eabi-gcc >/dev/null || { echo "arm-none-eabi-gcc fehlt" >&2; exit 1; }
mkdir -p "$DIST"

for radio in "${TARGETS[@]}"; do
  case "$radio" in
    RT3S)     platform=MDUV380;     variant="" ;;
    RT3S-10W) platform=MDUV380;     variant=UV380_PLUS_10W ;;
    DM1701)   platform=RT84_DM1701; variant=DM1701 ;;
    MD9600)   platform=MD9600;      variant="" ;;
    MD380)    platform=MD380;       variant="" ;;
    MD2017)   platform=MD2017;      variant="" ;;
    *) echo "Unbekanntes Geraet: $radio (RT3S|RT3S-10W|DM1701)" >&2; exit 2 ;;
  esac
  bdir="build-$radio"
  echo "==> OpenN8 $radio ($platform${variant:+/$variant})"
  rm -rf "$SRC/$bdir"
  make -C "$SRC" -j"$JOBS" all BUILD_DIR="$bdir" PLATFORM="$platform" VARIANT="$variant" OUT_NAME="OpenN8-$radio-nocodec"
  cp "$SRC/$bdir/OpenN8-$radio-nocodec.bin" "$DIST/"
  cp "$SRC/$bdir/MDUV380_FW.elf" "$DIST/OpenN8-$radio.elf"
  cp "$SRC/$bdir/MDUV380_FW.map" "$DIST/OpenN8-$radio.map"
  python3 "$ROOT/firmware/check_nocodec.py" "$DIST/OpenN8-$radio-nocodec.bin"
done

( cd "$DIST" && sha256sum OpenN8-*.bin > SHA256SUMS-OpenN8 2>/dev/null || shasum -a 256 OpenN8-*.bin > SHA256SUMS-OpenN8 )
echo "Fertig: $DIST"
