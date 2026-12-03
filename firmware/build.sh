#!/usr/bin/env bash
# N8-OpenGD77 – Firmware-Build fuer die MK22-Geraete
# Aufruf: firmware/build.sh [GD77|GD77s|DM1801|RD5R|all]
#         LINE=next firmware/build.sh [GD77|GD77s|DM1801|DM1801A|RD5R|all]
#         VOCODER=n8 LINE=next firmware/build.sh [...]   (Laborbau mit N8-Vocoder statt Spender-Codec)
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
VOCODER="${VOCODER:-ambe}"
SUFFIX="nocodec"
if [[ "$VOCODER" == "n8" ]]; then
  [[ "$LINE" == "next" ]] || { echo "VOCODER=n8 gibt es nur fuer LINE=next" >&2; exit 2; }
  PREFIX="$PREFIX-N8V"; SUFFIX="selbstbau"
  echo "Hinweis: N8-Vocoder (GPL-3.0) + OpenGD77 (nicht kommerziell) = nicht weitergeben, nur selbst flashen." >&2
fi
DIST="$ROOT/dist/firmware"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
TARGETS=("$@")
[[ ${#TARGETS[@]} -eq 0 || "${TARGETS[0]}" == "all" ]] && TARGETS=("${ALL[@]}")

command -v arm-none-eabi-gcc >/dev/null || { echo "arm-none-eabi-gcc fehlt" >&2; exit 1; }
mkdir -p "$DIST"

for radio in "${TARGETS[@]}"; do
  [[ " ${ALL[*]} " == *" $radio "* ]] || { echo "Unbekanntes Geraet fuer $LINE: $radio" >&2; exit 2; }
  bdir="$SRC/build-$radio"; [[ "$VOCODER" == "n8" ]] && bdir="$SRC/build-n8v-$radio"
  echo "==> $radio"
  rm -rf "$bdir"; mkdir -p "$bdir"
  ( cd "$bdir" && make -f ../Makefile -j"$JOBS" RADIO="$radio" VOCODER="$VOCODER" all )
  cp "$bdir/bin/firmware.bin" "$DIST/$PREFIX-$radio-$SUFFIX.bin"
  cp "$bdir/bin/firmware.axf" "$DIST/$PREFIX-$radio.elf"
  cp "$bdir/firmware.map"     "$DIST/$PREFIX-$radio.map"
done

( cd "$DIST" && sha256sum *.bin > SHA256SUMS 2>/dev/null || shasum -a 256 *.bin > SHA256SUMS )
echo "Fertig: $DIST"
