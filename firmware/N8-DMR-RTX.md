# N8-DMR-RTX – die eigene N8-Firmware

N8-DMR-RTX ist eine neue Firmware für die MK22-Funkgeräte (GD-77, DM-1801 und später GD-77S, DM-1801A, RD-5R)
und den **Retevis RT3S** (baugleich TYT MD-UV380/390, mit GPS), gebaut auf [OpenRTX](https://github.com/OpenRTX/OpenRTX) und komplett unter **GPL-3.0**. Sie enthält **keinen
OpenGD77-Code**. Dadurch kann sie den freien **N8-Vocoder** (GPL-3.0) als DMR-Sprachcodec mitbringen und ohne
Hersteller-Codec und ohne Lizenzkonflikt verteilt werden.

> [!WARNING]
> **Vorschau.** Version 0.5 kann FM (und GPS auf dem RT3S). **DMR-Empfang** mit dem N8-Vocoder ist als **Testfassung**
> auf RT3S und DM-1701 drin (siehe „DMR testen“), Senden in DMR folgt. GD-77/DM-1801 haben noch kein DMR.
> Bisher nur im Emulator getestet, noch nicht auf echter Hardware.

| GD-77 / DM-1801 (128x64) | Retevis RT3S (160x128, Farbe) |
|---|---|
| ![Start und S-Meter](../docs/screenshots/n8-dmr-rtx-demo.gif) | ![RT3S im N8-Farbdesign](../docs/screenshots/n8-dmr-rtx-rt3s-demo.gif) |

## Geräte

| Gerät | Datei | Flashen | Stand |
|---|---|---|---|
| Radioddity GD-77 | `N8-DMR-RTX-GD77.bin` | N8-CPS, SGL-Bootloader | Vorschau |
| Baofeng DM-1801 / DM-860 | `N8-DMR-RTX-DM1801.bin` | N8-CPS, SGL-Bootloader | Vorschau |
| **Retevis RT3S**, TYT MD-UV380/390 | `N8-DMR-RTX-RT3S-MD-UV380.bin` | N8-CPS, USB-DFU | Vorschau, mit GPS, DMR-Empfang (Test) |
| **Baofeng DM-1701**, Retevis RT84 | `N8-DMR-RTX-DM1701.bin` | N8-CPS, USB-DFU | Vorschau, DMR-Empfang (Test) |

## DMR testen (0.5, RT3S und DM-1701)

1. **MONI + 5** schaltet die Betriebsart FM → **DMR** → M17. **MONI + 1** wählt den Farbcode (CC0 bis CC15),
   **MONI + 3** den Zeitschlitz. Am besten zuerst mit einem Hotspot oder simplex testen: Diese Fassung empfängt
   beide Zeitschlitze, die Auswahl nach TS kommt in der nächsten Fassung.
2. Bei einem Ruf zeigt die Karte statt der Frequenz **TG** bzw. **PC** (Privatruf) mit Nummer und darunter die
   **DMR-ID** des Sprechers, die LED leuchtet grün und der N8-Vocoder spielt die Sprache ab.
3. Unter den Pillen steht eine **Diagnosezeile**, z. B. `08 10 10 00 E0 B42 V`: Ereignis (0x82), Rahmentyp (0x51),
   Farbcode (0x52), Register 0x50, **E** = FEC-Fehler des letzten Sprach-Bursts, **B** = Zahl der Bursts, am Ende
   die Sprachquelle (**V** = Vocoder-Schnittstelle, **R** = RX-RAM, **?** = noch offen). Ein Foto dieser Zeile
   während eines Rufs hilft beim Einmessen, falls etwas nicht klappt.

![DMR-Gruppenruf auf dem RT3S (Emulator)](../docs/screenshots/n8-dmr-rtx-rt3s-dmr.png)

Im Emulator simuliert `dmr 262 2621234` einen Gruppenruf, `dmr 2629999 2621234 p` einen Privatruf, `dmr 0` beendet ihn.

## Was schon drin ist (0.4)

- **N8-Design:** animierte Startgrafik (Mondsichel und N8, Abtastkante, Balken), N8-Akzentfarbe auf Farbdisplays,
  „N8 DMR-RTX“ im Über-Menü.
- **Deutsche Bedienung:** alle Menüs und Meldungen auf Deutsch. Sprachansagen funktionieren weiter.
- **Flüssiges S-Meter:** ca. 30 Bilder pro Sekunde, stufenlose Skala statt ganzer S-Stufen, gedämpft wie ein
  Zeigerinstrument (schnell rauf, weich runter) und mit Spitzenwert-Marke, die kurz stehen bleibt.
- **N8-Design wie im N8-CPS (ab 0.3):** auf dem RT3S ein Nachtblau-Hintergrund mit weichen Lichtern (blau, violett,
  grün), Glas-Karten mit runden Ecken für Frequenz und S-Meter, Pillen für Betriebsart, Ton, Kanal und Freifunk,
  Akku als kleine Pille, Auswahl in N8-Blau mit Glanzkante. Auf GD-77/DM-1801 Mondsichel in der Kopfzeile,
  Betriebsart als Pille und runde Auswahlbalken.
- **S-Meter mit Farbverlauf:** N8-Blau bis S5, Grün bei S9, Bernstein und Rot darüber, S-Stufe und dBm als Text,
  Squelch-Marke als kleines Dreieck und Spitzenwert-Strich.
- **Menü mit Symbolen (ab 0.4):** Das Hauptmenü ist ein Raster aus eigenen N8-Symbolen, auf dem RT3S als farbige
  Kacheln (3x2 je Seite), auf GD-77/DM-1801 als 4 Symbole je Seite. ◄/► ein Symbol weiter, ▲/▼ eine Zeile.
- **Squelch im Hauptmenü:** erster Menüpunkt. Große Anzeige der Stufe (AUS, S1 bis S9+20), Segmentleiste und darunter
  das Live-S-Meter, so sieht man sofort, ab wann die Rauschsperre öffnet. Mit ◄/► oder ▲/▼ einstellen.
- **GPS (RT3S):** Position, Höhe, Geschwindigkeit, Satelliten und Kompass auf der GPS-Seite, Uhrzeit aus GPS.
  GPS lässt sich unter *Einstellungen › GPS* ein- und ausschalten.
- **Freifunk-Sperre:** Empfangen geht überall. Auf PMR446 (16 Kanäle, FM und DMR) und Freenet (6 Kanäle, nur FM)
  wird nur auf den zugelassenen Kanälen, nur mit 12,5 kHz und höchstens 500 mW gesendet. Unter
  *Einstellungen › Funk › Freifunk* lässt sich der Freifunk-Modus einschalten: dann wird außerhalb dieser Kanäle gar
  nicht gesendet.

## Fahrplan

| Etappe | Inhalt | Stand |
|---|---|---|
| 1 | Fundament: OpenRTX-Basis, N8-Design, deutsche Menüs, S-Meter, Freifunk, CI | **fertig (0.1)**, RT3S und Farbdesign in 0.2, N8-Glas-Design und Squelch-Menü in 0.3, Symbol-Menü in 0.4 |
| 2 | Weitere Geräte: DM-1801A, RD-5R, GD-77S (ohne Display, mit Sprachansagen) | geplant |
| 3 | DMR-Empfang: HR-C6000 im DMR-Modus, Zeitschlitze, Color Code, Rufzeichenanzeige, N8-Vocoder-Decoder | geplant |
| 4 | DMR-Senden: N8-Vocoder-Encoder, TG- und Privatrufe, Freifunk-Sperre für DMR, **DMR-APRS** (siehe unten) | geplant |
| 5 | Kompakter Codeplug (weniger TG-/Kontaktplätze) und volle CPS-Unterstützung | geplant |
| 6 | DMR auf STM32-Geräten (RT3S/MD-UV380/390, MD-9600, DM-1701) mit demselben DMR-Stapel | geplant (RT3S mit FM und GPS schon in 0.2) |

### DMR-APRS (RT3S und alle Geräte mit GPS)

Die GPS-Position wird auf zwei Wegen gesendet, beides einstellbar pro Kanal:

- **Inband:** während eines Sprachdurchgangs steckt die Position im Embedded-LC (GPS-Info nach ETSI TS 102 361-2).
  Gegenstellen und Netze, die das auswerten, sehen den Standort, ohne dass ein extra Datenpaket gesendet wird.
- **An TG oder Privatruf:** nach dem Durchgang oder im festen Takt wird die Position als Datenpaket an eine
  einstellbare Talkgroup oder eine private ID gesendet (z. B. ein APRS-Gateway wie BrandMeister 262999). Taktzeit,
  Ziel und Symbol stellt man im Codeplug ein.

Die Freifunk-Sperre gilt auch für APRS-Pakete: kein Senden außerhalb der erlaubten Kanäle und Leistung.

Der DMR-Teil wird nach der öffentlichen ETSI-Norm TS 102 361 und den Datenblättern der Chips neu geschrieben.

## Speicher (GD-77, Version 0.1)

| | belegt | frei |
|---|---|---|
| Flash | 185 KB von 494 KB | 309 KB |
| RAM (statisch) | 8 KB von 128 KB | Rest für Threads und Puffer |

Der N8-Vocoder braucht etwa 103 KB Flash und 48 KB RAM (Zustand, Encoder-Historie, eigener Stack). Er passt also
mit Luft für den DMR-Protokollstapel. Damit es auch mit DMR-ID-Datenbank passt, bekommt der Codeplug in Etappe 5
weniger Talkgroup- und Kontaktplätze als OpenGD77.

## Bauen

```sh
# Firmware (im OpenRTX-Container, braucht arm-miosix-eabi-gcc und meson)
docker run --rm -v "$PWD":/w -w /w ghcr.io/openrtx/openrtx-devcontainer:latest firmware/build-n8-dmr-rtx.sh all

firmware/build-n8-dmr-rtx.sh test       # Host-Tests (gcc)
firmware/build-n8-dmr-rtx.sh check      # Herkunftsprüfung: keine OpenGD77-Kennungen im Quellcode
firmware/build-n8-dmr-rtx.sh emulator   # Linux-Emulator 128x64 (SDL2, libcodec2)
```

Ergebnis: `dist/firmware/N8-DMR-RTX-GD77.bin`, `N8-DMR-RTX-DM1801.bin`, `N8-DMR-RTX-RT3S-MD-UV380.bin` und `N8-DMR-RTX-DM1701.bin`.
`build-n8-dmr-rtx.sh emulator` baut zusätzlich den Farb-Emulator 160x128 wie beim RT3S.

## Flashen

Mit dem N8-CPS wie jede andere Firmware: Gerät in den Bootloader-Modus bringen, `N8-DMR-RTX-<Gerät>.bin` wählen,
flashen. Eine offizielle Firmware als Codec-Spender ist **nicht nötig**. Auf der Kommandozeile:

```sh
n8gd77 flash N8-DMR-RTX-GD77.bin -r GD77
n8gd77 sgl N8-DMR-RTX-GD77.bin -r GD77 -o N8-DMR-RTX-GD77.sgl   # für den Hersteller-Updater
```

**RT3S / MD-UV380:** Gerät mit gedrückter PTT- und oberer Seitentaste einschalten (LED blinkt, DFU-Modus), im CPS
`N8-DMR-RTX-RT3S-MD-UV380.bin` wählen und flashen. Der CPS verschlüsselt das Image passend zum Modell, der
Bootloader bleibt unangetastet. Kommandozeile: `n8gd77 flash-stm N8-DMR-RTX-RT3S-MD-UV380.bin -r RT3S`.
**DM-1701 / RT84:** genauso per USB-DFU mit `N8-DMR-RTX-DM1701.bin`.
Den Codeplug bearbeitet man auf dem RT3S vorerst am Gerät, der Codeplug-Editor im CPS folgt mit Etappe 5.

Zurück zu OpenGD77 oder zur Hersteller-Firmware geht jederzeit über den Bootloader. Der OpenGD77-Codeplug wird von
N8-DMR-RTX gelesen, aber noch nicht vollständig genutzt.

## Herkunft und Lizenz

- Grundlage: OpenRTX, Commit `95f7c42` vom 02.12.2026, GPL-3.0-or-later. Die Herkunft ist in der Git-Historie
  nachvollziehbar (erster Commit = unveränderter Import).
- Eigene N8-Teile liegen unter `openrtx/src/n8/` und `openrtx/include/n8/` (GPL-3.0-or-later), kleine Anpassungen im
  OpenRTX-Code sind mit `N8:` kommentiert.
- Aus der OpenRTX-Kopie entfernt: die Hilfsskripte `bin2sgl.py` und `gd-77_firmware_loader.py`, die von
  OpenGD77-Autoren stammen. Verschlüsseln und Flashen übernimmt der N8-CPS.
- Die CI prüft bei jedem Build, dass keine OpenGD77-Urheberkennungen in den Quellen stehen.
