#!/usr/bin/env bash
# OpenN8 – N8-Firmware auf Basis von OpenGD77 fuer alle unterstuetzten Geraete
# Aufruf: firmware/build-openn8.sh [Geraet ...|all|stm32|mk22]
#   STM32 (Quelle openn8/stm32, OpenGD77 R20260131): RT3S RT3S-10W DM1701
#   MK22  (Quelle openn8/mk22,  OpenGD77 Stand 2023): GD77 GD77s DM1801 DM1801A RD5R
# Ergebnis: dist/firmware/OpenN8-<Geraet>-nocodec.bin (+ .elf, .map)
#
# Die Images enthalten KEINEN AMBE-Codec. Der OpenN8-CPS setzt ihn beim Flashen lokal ein:
# STM32 aus der offiziellen TYT-MD-9600-Firmware v26.45, MK22 aus der offiziellen GD-77-Firmware 4.3.6.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist/firmware"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
STM=(RT3S RT3S-10W DM1701)
MK22=(GD77 GD77s DM1801 DM1801A RD5R)
TARGETS=("$@")
case "${TARGETS[0]:-all}" in
  all)   TARGETS=("${STM[@]}" "${MK22[@]}") ;;
  stm32) TARGETS=("${STM[@]}") ;;
  mk22)  TARGETS=("${MK22[@]}") ;;
esac

command -v arm-none-eabi-gcc >/dev/null || { echo "arm-none-eabi-gcc fehlt" >&2; exit 1; }
mkdir -p "$DIST"

build_stm() {
  local radio=$1 platform=$2 variant=$3 src="$ROOT/firmware/openn8/stm32" bdir="build-$1"
  rm -rf "$src/$bdir"
  make -C "$src" -j"$JOBS" all BUILD_DIR="$bdir" PLATFORM="$platform" VARIANT="$variant" OUT_NAME="OpenN8-$radio-nocodec"
  cp "$src/$bdir/OpenN8-$radio-nocodec.bin" "$DIST/"
  cp "$src/$bdir/MDUV380_FW.elf" "$DIST/OpenN8-$radio.elf"
  cp "$src/$bdir/MDUV380_FW.map" "$DIST/OpenN8-$radio.map"
}

build_mk22() {
  local radio=$1 src="$ROOT/firmware/openn8/mk22" bdir="$ROOT/firmware/openn8/mk22/build-$1"
  rm -rf "$bdir"; mkdir -p "$bdir"
  ( cd "$bdir" && make -f ../Makefile -j"$JOBS" RADIO="$radio" all )
  cp "$bdir/bin/firmware.bin" "$DIST/OpenN8-$radio-nocodec.bin"
  cp "$bdir/bin/firmware.axf" "$DIST/OpenN8-$radio.elf"
  cp "$bdir/firmware.map"     "$DIST/OpenN8-$radio.map"
}

for radio in "${TARGETS[@]}"; do
  echo "==> OpenN8 $radio"
  case "$radio" in
    RT3S)     build_stm RT3S MDUV380 "" ;;
    RT3S-10W) build_stm RT3S-10W MDUV380 UV380_PLUS_10W ;;
    DM1701)   build_stm DM1701 RT84_DM1701 DM1701 ;;
    GD77|GD77s|DM1801|DM1801A|RD5R) build_mk22 "$radio" ;;
    *) echo "Unbekanntes Geraet: $radio" >&2; exit 2 ;;
  esac
  python3 "$ROOT/firmware/check_nocodec.py" "$DIST/OpenN8-$radio-nocodec.bin"
done

( cd "$DIST" && sha256sum OpenN8-*.bin > SHA256SUMS 2>/dev/null || shasum -a 256 OpenN8-*.bin > SHA256SUMS )
echo "Fertig: $DIST"
