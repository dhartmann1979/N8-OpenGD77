#!/usr/bin/env bash
# OpenN8 DMR Firmware fuer alle unterstuetzten Geraete
# Aufruf: firmware/build-openn8.sh [Geraet ...|all|stm32|mk22]
#   STM32 (Quelle N8-GD-88/RadioFoundry, MIT, Stand in firmware/n8-gd-88.lock): RT3S RT3S-10W DM1701
#   MK22  (Quelle openn8/mk22, OpenGD77 Stand 2023): GD77 GD77s DM1801 DM1801A RD5R
# Ergebnis: dist/firmware/OpenN8-<Geraet>-nocodec.bin (+ .elf, .map)
#
# Die Images enthalten KEINEN AMBE-Codec. Der OpenN8-CPS setzt ihn beim Flashen lokal ein:
# DM-1701 aus TYT MD-9600 v26.45 oder DM-1701-Original, RT3S aus RT3S/MD-UV380-Original, MK22 aus GD-77 4.3.6.
# STM32: N8GD88=<Checkout> setzen, sonst wird der Stand aus firmware/n8-gd-88.lock nach firmware/n8-gd-88 geholt.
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

n8gd88_src() {
  local dir="${N8GD88:-$ROOT/firmware/n8-gd-88}" repo commit
  repo=$(sed -n 's/^repo=//p' "$ROOT/firmware/n8-gd-88.lock")
  commit=$(sed -n 's/^commit=//p' "$ROOT/firmware/n8-gd-88.lock")
  if [ ! -f "$dir/Makefile" ]; then
    git clone -q "$repo" "$dir" >&2
    git -C "$dir" checkout -q "$commit"
  fi
  [ -n "$(ls -A "$dir/third_party/tinyusb" 2>/dev/null)" ] || ( cd "$dir" && tools/checkout-submodules.sh >&2 )
  # OpenN8-Aenderungen an N8-GD-88 (firmware/n8-gd-88-patches): Freenet FM+digital, Betriebsart im Codeplug
  local p
  for p in "$ROOT"/firmware/n8-gd-88-patches/*.patch; do
    [ -f "$p" ] || continue
    if git -C "$dir" apply --reverse --check "$p" 2>/dev/null; then
      continue  # schon drin
    fi
    git -C "$dir" apply "$p" || { echo "Patch $(basename "$p") passt nicht auf N8-GD-88" >&2; exit 1; }
  done
  # Name im Geraet: OpenN8 (Herkunft N8-GD-88/RadioFoundry bleibt im Info-Text)
  sed -i 's/"N8-GD-88  ", "N8 ", ""/"OpenN8  ", "N8 ", ""/' "$dir/core/ui/ui_screens.c"
  sed -i 's|sb_str(&b, "N8-GD-88 (RadioFoundry)\\n");|sb_str(\&b, "OpenN8 (N8-GD-88/RadioFoundry)\\n");|' "$dir/core/ui/ui_menus.c"
  grep -q '"OpenN8  "' "$dir/core/ui/ui_screens.c" && grep -q 'OpenN8 (N8-GD-88/RadioFoundry)' "$dir/core/ui/ui_menus.c" \
    || { echo "OpenN8-Namen nicht eingesetzt" >&2; exit 1; }
  echo "$dir"
}

build_stm() {
  local radio=$1 board=$2 power=${3:-} src out
  src=$(n8gd88_src)
  out=$board${power:+-$power}
  # Spanisch aus, damit die N8-Funktionen in die 720 KB passen; Deutsch ist Standard
  make -C "$src" -j"$JOBS" BOARD="$board" ${power:+POWER=$power} LTO=1 CONFIG_LANG_ES=n
  cp "$src/build/$out/rfoundry_$out.bin" "$DIST/OpenN8-$radio-nocodec.bin"
  cp "$src/build/$out/rfoundry_$out.elf" "$DIST/OpenN8-$radio.elf"
  cp "$src/build/$out/rfoundry_$out.map" "$DIST/OpenN8-$radio.map" 2>/dev/null || true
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
    RT3S)     build_stm RT3S mduv380 ;;
    RT3S-10W) build_stm RT3S-10W mduv380 10w ;;
    DM1701)   build_stm DM1701 dm1701 ;;
    GD77|GD77s|DM1801|DM1801A|RD5R) build_mk22 "$radio" ;;
    *) echo "Unbekanntes Geraet: $radio" >&2; exit 2 ;;
  esac
  python3 "$ROOT/firmware/check_nocodec.py" "$DIST/OpenN8-$radio-nocodec.bin"
done

( cd "$DIST" && sha256sum OpenN8-*.bin > SHA256SUMS 2>/dev/null || shasum -a 256 OpenN8-*.bin > SHA256SUMS )
echo "Fertig: $DIST"
