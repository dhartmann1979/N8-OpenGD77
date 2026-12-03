#!/usr/bin/env bash
# N8 OpenGD77 CPS – Linux-Pakete bauen: DEB (Debian, Ubuntu, Mint), RPM (Fedora, openSUSE), Arch (pacman, nur x86_64).
#   cps/packaging/linux/build-packages.sh <bin-ordner> <version> <amd64|arm64> <ziel-ordner>
# Braucht nfpm (https://nfpm.goreleaser.com).
set -euo pipefail
cd "$(dirname "$0")/../../.."
BIN="$(realpath "${1:?Bin-Ordner fehlt}")"; V="${2:?Version fehlt}"; A="${3:?Architektur fehlt}"; OUT="${4:?Ziel-Ordner fehlt}"
mkdir -p "$OUT"; OUT="$(realpath "$OUT")"
command -v nfpm >/dev/null || { echo "nfpm fehlt – siehe https://nfpm.goreleaser.com/install/" >&2; exit 1; }
for f in n8-opengd77-cps n8gd77; do test -x "$BIN/$f" || { echo "$BIN/$f fehlt" >&2; exit 1; }; done
CFG="$(mktemp --suffix=.yaml)"; trap 'rm -f "$CFG"' EXIT
sed -e "s#\${N8_BIN}#$BIN#g" -e "s#\${N8_VERSION}#$V#g" -e "s#\${N8_ARCH}#$A#g" cps/packaging/nfpm.yaml > "$CFG"
pk=(deb rpm); [ "$A" = amd64 ] && pk+=(archlinux)
for p in "${pk[@]}"; do nfpm package -f "$CFG" -p "$p" -t "$OUT/"; done
ls -l "$OUT"
