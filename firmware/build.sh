#!/usr/bin/env bash
# N8-OpenGD77 – Firmware-Build fuer die MK22-Geraete
# Aufruf: firmware/build.sh [GD77|GD77s|DM1801|RD5R|all]
# Ergebnis: dist/firmware/N8-OpenGD77-<Geraet>-nocodec.bin (+ .elf, .map)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/firmware/opengd77"
DIST="$ROOT/dist/firmware"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
TARGETS=("$@")
[[ ${#TARGETS[@]} -eq 0 || "${TARGETS[0]}" == "all" ]] && TARGETS=(GD77 GD77s DM1801 RD5R)

command -v arm-none-eabi-gcc >/dev/null || { echo "arm-none-eabi-gcc fehlt" >&2; exit 1; }
mkdir -p "$DIST"

for radio in "${TARGETS[@]}"; do
  case "$radio" in GD77|GD77s|DM1801|RD5R) ;; *) echo "Unbekanntes Geraet: $radio" >&2; exit 2;; esac
  bdir="$SRC/build-$radio"
  echo "==> $radio"
  rm -rf "$bdir"; mkdir -p "$bdir"
  ( cd "$bdir" && make -f ../Makefile -j"$JOBS" RADIO="$radio" all )
  cp "$bdir/bin/firmware.bin" "$DIST/N8-OpenGD77-$radio-nocodec.bin"
  cp "$bdir/bin/firmware.axf" "$DIST/N8-OpenGD77-$radio.elf"
  cp "$bdir/firmware.map"     "$DIST/N8-OpenGD77-$radio.map"
done

( cd "$DIST" && sha256sum *.bin > SHA256SUMS 2>/dev/null || shasum -a 256 *.bin > SHA256SUMS )
echo "Fertig: $DIST"
