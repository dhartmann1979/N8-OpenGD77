#!/usr/bin/env bash
# N8-DMR-RTX – eigene N8-Firmware auf OpenRTX-Basis (GPL-3.0)
#
# Firmware fuer MK22-Geraete braucht die OpenRTX-Toolchain (arm-miosix-eabi-gcc,
# meson), z. B. im Container ghcr.io/openrtx/openrtx-devcontainer.
#
# Aufruf:
#   firmware/build-n8-dmr-rtx.sh [gd77|dm1801|mduv3x0|dm1701|all]   Firmware bauen
#   firmware/build-n8-dmr-rtx.sh test                 Host-Tests (gcc)
#   firmware/build-n8-dmr-rtx.sh emulator             Linux-Emulator 128x64 (SDL2, codec2)
#   firmware/build-n8-dmr-rtx.sh check                Herkunftspruefung (kein OpenGD77-Code)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/firmware/n8-dmr-rtx"
DIST="$ROOT/dist/firmware"
VERSION="$(tr -d ' \n' < "$SRC/N8-VERSION")"
TARGETS=("$@")
[[ ${#TARGETS[@]} -eq 0 || "${TARGETS[0]}" == "all" ]] && TARGETS=(gd77 dm1801 mduv3x0 dm1701)

# radio_tool wird nur zum Flashen per Meson gebraucht, nicht zum Bauen
stub_radio_tool() {
  ( cd "$SRC" && meson subprojects download radio_tool >/dev/null 2>&1 || true )
  if [[ ! -x "$SRC/subprojects/radio_tool/radio_tool" ]]; then
    mkdir -p "$SRC/subprojects/radio_tool"
    printf '#!/bin/sh\necho "radio_tool: nur Platzhalter" >&2\nexit 1\n' > "$SRC/subprojects/radio_tool/radio_tool"
    chmod +x "$SRC/subprojects/radio_tool/radio_tool"
  fi
}

case "${TARGETS[0]}" in
  test)
    mkdir -p "$ROOT/build-n8test"
    for t in "$SRC"/tests/n8/test_*.c; do
      n="$(basename "$t" .c)"
      gcc -Wall -Wextra -Werror -I"$SRC/openrtx/include" -I"$SRC/platform/targets/linux" \
          "$t" "$SRC/openrtx/src/n8/freifunk.c" -o "$ROOT/build-n8test/$n"
      "$ROOT/build-n8test/$n"
    done
    exit 0 ;;
  check)
    # Die Firmware darf keinen OpenGD77-Code enthalten (Lizenz). Gesucht wird nach
    # Urheber- und Projektkennungen in allen eingecheckten Quelldateien.
    cd "$ROOT"
    hits="$(git ls-files firmware/n8-dmr-rtx | grep -E '\.(c|cpp|h|hpp|S|s|ld|py)$' \
      | xargs grep -nE 'VK3KYY|DG4KLU|F1RMB|DL4LEX|G4EML|EW1ADG|rogerclark|Roger Clark|Kai Ludwig|Caujolle' || true)"
    if [[ -n "$hits" ]]; then echo "Verdaechtige Herkunft gefunden:"; echo "$hits"; exit 1; fi
    echo "Herkunftspruefung ok: keine OpenGD77-Kennungen in firmware/n8-dmr-rtx"
    exit 0 ;;
  emulator)
    stub_radio_tool
    cd "$SRC"
    [[ -d build_linux ]] || meson setup build_linux
    meson compile -C build_linux openrtx_linux_smallscreen
    mkdir -p "$DIST" && cp build_linux/openrtx_linux_smallscreen "$DIST/N8-DMR-RTX-Emulator"
    exit 0 ;;
esac

stub_radio_tool
mkdir -p "$DIST"
cd "$SRC"
[[ -d build_cm4 ]] || meson setup --cross-file cross_cm4.txt build_cm4

for t in "${TARGETS[@]}"; do
  case "$t" in
    gd77)   name="GD77" ;;
    dm1801) name="DM1801" ;;
    # Retevis RT3S = TYT MD-UV380/390 (STM32F405, Farbdisplay, GPS)
    mduv3x0) name="RT3S-MD-UV380" ;;
    # Baofeng DM-1701 / Retevis RT84 (STM32F405, Farbdisplay)
    dm1701) name="DM1701" ;;
    *) echo "Unbekanntes Ziel: $t" >&2; exit 2 ;;
  esac
  echo "==> N8-DMR-RTX $VERSION fuer $name"
  # Nur das Roh-Image: Verschluesseln und Flashen uebernimmt der N8-CPS
  # (MK22: n8gd77 flash / n8gd77 sgl, STM32: n8gd77 flash-stm per USB-DFU ab 0x0800C000)
  meson compile -C build_cm4 "openrtx_${t}_bin"
  cp "build_cm4/openrtx_${t}_bin" "$DIST/N8-DMR-RTX-$name.bin"
  cp "build_cm4/openrtx_${t}"     "$DIST/N8-DMR-RTX-$name.elf"
done

( cd "$DIST" && sha256sum N8-DMR-RTX-*.bin > SHA256SUMS-n8-dmr-rtx )
echo "Fertig: $DIST"
