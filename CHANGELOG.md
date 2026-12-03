# Changelog

## v0.2.0

### N8-CPS
- **N8-Paketquelle:** eigene Linux-Pakete `n8-opengd77-cps` als DEB (amd64, arm64), RPM (x86_64, aarch64) und Arch-Paket
  (x86_64) – mit Startmenü-Eintrag, Icons in allen Größen, AppStream-Beschreibung und udev-Regel.
- **Handbuch** mit Schritt-für-Schritt-Bildern: [docs/anleitung/de](docs/anleitung/de/README.md).
- Info-Seite mit Version und Impressum.
- Dateipfade werden vorne gekürzt, damit der Dateiname sichtbar bleibt (vorher rutschte der Schrägstrich ans Ende).
- App-Kennung auf `de.dien8schicht.n8_opengd77_cps` vereinheitlicht (wie die anderen N8-Programme).

## v0.1.1

### Firmware (OpenGD77)
- Fehler behoben: PIN-Eingabe in der Meldungsbox nutzte `sprintf` mit überlappenden Puffern (undefiniertes Verhalten).
- Fehler behoben: USB-Deskriptor berechnete die Anzahl der Schnittstellen-Einstellungen mit dem falschen Typ.
- Fehler behoben: `isalpha()` mit vorzeichenbehaftetem `char` im Hotspot-Modus (undefiniertes Verhalten bei Umlauten).
- Alle 57 Compiler-Warnungen je Gerät beseitigt (Formatangaben, Zeigertypen); die CI lässt keine neuen Warnungen mehr zu.

## v0.1.0

Erste Vorabversion von N8-OpenGD77. **Noch nicht an echter Hardware getestet.**

### Firmware
- OpenGD77 (letzter öffentlicher Stand, GPLv2) für **GD-77, GD-77S, DM-1801/A, RD-5R**, gebaut mit GCC 13.
  Dateien `N8-OpenGD77-<Gerät>-nocodec.bin` – **ohne AMBE-Codec**, der wird beim Flashen lokal eingesetzt.
- OpenRTX v0.4.5 (GPLv3) für **MD-UV380/390, MD-9600, DM-1701, MD-380/390**.
  Dateien `N8-OpenRTX-<Gerät>.wrapped.bin` für den Hersteller-Updater oder `radio_tool`.
  Hinweis: OpenRTX kann FM und M17, aber **kein DMR**.

### N8-CPS 0.1.0
- Windows, macOS und Linux, jeweils x64 und arm64, im N8-Glasdesign.
- Codeplug lesen, speichern (`.g77`) und schreiben.
- OpenGD77-Firmware flashen; der Codec wird dabei aus der offiziellen GD-77-Firmware 3.1.1 eingesetzt, die du selbst beim Hersteller lädst.
- Kommandozeile `n8gd77` (list, read, write, flash, patch, sgl).

### Downloads
| Datei | Für |
|---|---|
| `*_x64-setup.exe`, `*.msi` | Windows x64 |
| `*_arm64-setup.exe` | Windows arm64 |
| `*_x64.dmg` / `*_aarch64.dmg` | macOS Intel / Apple Silicon (nicht signiert: Rechtsklick → Öffnen) |
| `*.deb`, `*.rpm`, `*.AppImage` | Linux x64 und arm64 |
