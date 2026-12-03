#!/bin/sh
# N8 OpenGD77 CPS – nach Installation/Update: Menü- und Icon-Caches auffrischen, udev-Regel laden.
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor 2>/dev/null || true
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications 2>/dev/null || true
if command -v udevadm >/dev/null 2>&1; then
  udevadm control --reload-rules 2>/dev/null || true
  udevadm trigger --subsystem-match=usb --subsystem-match=hidraw --subsystem-match=tty 2>/dev/null || true
fi
echo "N8 OpenGD77 CPS installiert – Start über das Menü, mit: n8-opengd77-cps oder per Kommandozeile: n8gd77"
echo "Funkgerät danach einmal neu anstecken, damit die USB-Rechte greifen."
exit 0
