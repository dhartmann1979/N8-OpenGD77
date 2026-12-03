#!/usr/bin/env bash
# N8-OpenGD77 – OpenRTX-Build fuer die STM32-Geraete (TYT/Baofeng)
# Braucht die OpenRTX-Toolchain (arm-miosix-eabi-gcc, meson, radio_tool),
# z. B. im Container ghcr.io/openrtx/openrtx-devcontainer.
# Aufruf: firmware/build-openrtx.sh [mduv3x0|md9600|dm1701|md3x0|all]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/firmware/openrtx"
DIST="$ROOT/dist/firmware"
TARGETS=("$@")
[[ ${#TARGETS[@]} -eq 0 || "${TARGETS[0]}" == "all" ]] && TARGETS=(mduv3x0 md9600 dm1701 md3x0)

[[ -f "$SRC/meson.build" ]] || { echo "OpenRTX fehlt: git submodule update --init" >&2; exit 1; }
mkdir -p "$DIST"
cd "$SRC"
[[ -d build_cm4 ]] || meson setup --cross-file cross_cm4.txt build_cm4

for t in "${TARGETS[@]}"; do
  case "$t" in
    mduv3x0) name="MD-UV380-390" ;;
    md9600)  name="MD-9600" ;;
    dm1701)  name="DM-1701" ;;
    md3x0)   name="MD-380-390" ;;
    *) echo "Unbekanntes Ziel: $t" >&2; exit 2 ;;
  esac
  echo "==> OpenRTX $name"
  meson compile -C build_cm4 "openrtx_${t}_bin" "openrtx_${t}_wrap"
  cp "build_cm4/openrtx_${t}_bin"  "$DIST/N8-OpenRTX-$name.bin"
  cp "build_cm4/openrtx_${t}_wrap" "$DIST/N8-OpenRTX-$name.wrapped.bin"
  cp "build_cm4/openrtx_${t}"      "$DIST/N8-OpenRTX-$name.elf"
done

( cd "$DIST" && sha256sum N8-OpenRTX-*.bin > SHA256SUMS-openrtx )
echo "Fertig: $DIST"
