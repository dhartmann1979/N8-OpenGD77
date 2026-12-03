# Changelog

## v0.3.1

### N8-CPS: Listen und Bänder direkt im Codeplug-Editor
- **Relaisliste nach Band filtern** (2 m, 70 cm oder alle) und die Treffer mit einem Klick als Kanäle übernehmen.
- **Aus Bandplan:** je Band einen Kanal am Bandanfang anlegen, die Frequenz danach im Editor anpassen. Reine
  Empfangsbereiche werden automatisch „nur Empfang“.
- **Band-Auswahl im Kanal-Editor:** zeigt, in welchem Bandbereich ein Kanal liegt, springt beim Wechsel an den Bandanfang
  und warnt, wenn die Sendefrequenz in keinem Sendeband liegt oder eine Amateurfunk-Zulassung braucht.
- **Zusätzlich als Zone anlegen:** Kanäle aus Frequenzliste, Relaisliste oder Bandplan landen auf Wunsch gleich in einer
  neuen Zone (bei mehr als 80 Kanälen in mehreren).
- Kanalliste mit neuer Spalte **Band**. Überlappen sich Bereiche (z. B. LPD433 im 70-cm-Band), gewinnt das Sendeband.
- Handbuch und Screenshots aktualisiert.

## v0.3.0

### N8-CPS: Codeplug-Editor
- **Kanäle, Zonen, Kontakte und RX-Gruppen** direkt im CPS bearbeiten – lesen vom Gerät, schreiben aufs Gerät, öffnen und
  speichern als `.g77`. Unbekannte Einstellungen im Codeplug bleiben unverändert erhalten.
- **SQLite-Datenbank:** alles wird sofort lokal gespeichert; beim Lesen legt der CPS automatisch eine Sicherung ab.
- **Frequenzlisten zum Ankreuzen:** PMR446 (FM und DMR für FreeRadioID), Freenet, 2-m- und 70-cm-Simplex, DMR-Simplex,
  ISS und APRS. **Bandplan** für 2 m, 70 cm und die lizenzfreien Bänder.
- **Relaisliste** (RadioID.net und FreeRadioID) durchsuchen und als Kanal übernehmen.
- **Talkgroups:** rund 1.400 FreeRadioID-Talkgroups sind dabei, Suche nach Nummer oder Name.
- **DMR-IDs:** FreeRadioID.net und RadioID.net (Amateurfunk) laden, nachschlagen und **ins Gerät schreiben** – das Gerät zeigt
  dann Rufzeichen und Vornamen an. Bevorzugte Länder werden zuerst genommen, wenn nicht alle IDs passen.

### Freifunk (lizenzfrei)
- **Freifunk-Modus** im CPS: gesendet wird nur auf PMR446 (16 Kanäle) und Freenet (6 Kanäle, nur FM) mit höchstens 500 mW;
  alle anderen Kanäle werden „nur Empfang“. Empfangen geht überall.
- **Fest in der Firmware**, nicht abschaltbar: auf PMR446 und Freenet nur auf den zugelassenen Kanälen, mit 12,5 kHz und
  höchstens 500 mW senden, auf Freenet nur FM. Ist der Freifunk-Modus im Codeplug gesetzt, sperrt die Firmware das Senden
  außerhalb dieser Kanäle auch im VFO.

### Firmware N8-OpenGD77-NEXT (experimentell)
- Neue zweite Firmware-Linie auf dem **OpenGD77-Stand von 2023** (larsks/OpenGD77, 03.08.2023) für GD-77, GD-77S,
  DM-1801, **DM-1801A** (eigenes Image) und RD-5R: mit Satelliten-Modus, Hotspot-Verbesserungen und den neueren Menüs.
- Die **Freifunk-Sperre** steckt genauso fest drin wie in der klassischen Firmware.
- Codec-Spender ist die offizielle **GD-77-Firmware 4.3.6**; der CPS erkennt die Spender-Version selbst und setzt den
  Codec passend zum Image ein.
- Platz geschaffen, damit der Stand von 2023 mit der freien Toolchain vor den Codec-Bereich passt: rund 35 KB nicht
  initialisierte Puffer lagen als Nullen im Flash, `atof` zog die komplette `strtod`-Bibliothek nach.
- Kleiner Fehler behoben: Warteschleife beim Piepton prüfte `>> 0` statt `> 0`.
- Ungetestet auf echter Hardware – bitte erst ausprobieren, wenn die klassische Firmware schon läuft.

### Sonstiges
- Release-Bau repariert: App-Kennung ohne Unterstrich, macOS x64 baut auf Intel-Runnern.
- Handbuch und Screenshots für alle neuen Funktionen.

## v0.2.0

Nicht als eigenes Release erschienen (Bundler-Fehler bei der App-Kennung); alles steckt in v0.3.0.

### N8-CPS
- **N8-Paketquelle:** eigene Linux-Pakete `n8-opengd77-cps` als DEB (amd64, arm64), RPM (x86_64, aarch64) und Arch-Paket
  (x86_64) – mit Startmenü-Eintrag, Icons in allen Größen, AppStream-Beschreibung und udev-Regel.
- **Handbuch** mit Schritt-für-Schritt-Bildern: [docs/anleitung/de](docs/anleitung/de/README.md).
- Info-Seite mit Version und Impressum.
- Dateipfade werden vorne gekürzt, damit der Dateiname sichtbar bleibt (vorher rutschte der Schrägstrich ans Ende).
- App-Kennung `de.dien8schicht.n8-opengd77-cps` (der Bundler erlaubt keine Unterstriche).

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
