#!/usr/bin/env bash
# N8-OpenGD77 – Firmware-Build fuer die MK22-Geraete
# Aufruf: firmware/build.sh [GD77|GD77s|DM1801|RD5R|all]
#         LINE=next firmware/build.sh [GD77|GD77s|DM1801|DM1801A|RD5R|all]
# Ergebnis: dist/firmware/N8-OpenGD77-<Geraet>-nocodec.bin (+ .elf, .map)
#           bzw. N8-OpenGD77-NEXT-<Geraet>-nocodec.bin fuer den experimentellen Stand von 2023
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LINE="${LINE:-classic}"
case "$LINE" in
  classic) SRC="$ROOT/firmware/opengd77"; PREFIX="N8-OpenGD77"; ALL=(GD77 GD77s DM1801 RD5R) ;;
  next)    SRC="$ROOT/firmware/opengd77-next"; PREFIX="N8-OpenGD77-NEXT"; ALL=(GD77 GD77s DM1801 DM1801A RD5R) ;;
  *) echo "Unbekannte Linie: $LINE (classic|next)" >&2; exit 2 ;;
esac
DIST="$ROOT/dist/firmware"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
TARGETS=("$@")
[[ ${#TARGETS[@]} -eq 0 || "${TARGETS[0]}" == "all" ]] && TARGETS=("${ALL[@]}")

command -v arm-none-eabi-gcc >/dev/null || { echo "arm-none-eabi-gcc fehlt" >&2; exit 1; }
mkdir -p "$DIST"

for radio in "${TARGETS[@]}"; do
  [[ " ${ALL[*]} " == *" $radio "* ]] || { echo "Unbekanntes Geraet fuer $LINE: $radio" >&2; exit 2; }
  bdir="$SRC/build-$radio"
  echo "==> $radio"
  rm -rf "$bdir"; mkdir -p "$bdir"
  ( cd "$bdir" && make -f ../Makefile -j"$JOBS" RADIO="$radio" all )
  cp "$bdir/bin/firmware.bin" "$DIST/$PREFIX-$radio-nocodec.bin"
  cp "$bdir/bin/firmware.axf" "$DIST/$PREFIX-$radio.elf"
  cp "$bdir/firmware.map"     "$DIST/$PREFIX-$radio.map"
done

( cd "$DIST" && sha256sum *.bin > SHA256SUMS 2>/dev/null || shasum -a 256 *.bin > SHA256SUMS )
echo "Fertig: $DIST"
