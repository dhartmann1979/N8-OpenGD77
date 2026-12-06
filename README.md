# N8-OpenGD77

![N8 OpenGD77 CPS](docs/media/n8-cps-banner.webp)

OpenGD77-Firmware und ein plattformübergreifender CPS im N8-Design – ein Projekt von **Die N8schicht**.

> [!WARNING]
> Im Aufbau. Bitte noch nicht auf produktiv genutzte Funkgeräte flashen.

## Unterstützte Geräte

| Gerät | Firmware | Status |
|---|---|---|
| Radioddity GD-77 | OpenGD77 (MK22) | baut in CI |
| Radioddity GD-77S | OpenGD77 (MK22) | baut in CI |
| Baofeng DM-1801 / DM-1801A / DM-860 | OpenGD77 (MK22) | baut in CI |
| Baofeng RD-5R / DM-5R Tier 2 | OpenGD77 (MK22) | baut in CI |
| GD-77, GD-77S, DM-1801, DM-1801A, RD-5R | **N8-OpenGD77-NEXT** – OpenGD77 Stand 2023 (experimentell) | baut in CI |
| TYT MD-UV380/390, MD-9600, MD-380/390, Baofeng DM-1701 | OpenRTX v0.4.5 (FM + M17, **kein DMR**) | baut in CI |
| **Retevis RT3S** (MD-UV380/390, auch 10 W), **Baofeng DM-1701** / RT84 | **OpenN8** – OpenGD77 (STM32, R20260131) im N8-Design mit DMR; Codec lokal aus TYT MD-9600 v26.45 | baut in CI, neu in v0.8.0 |
| GD-77, DM-1801, **Retevis RT3S** (MD-UV380/390) | **N8-DMR-RTX** – eigene N8-Firmware (GPL-3.0, ohne OpenGD77-Code), Vorschau mit FM, RT3S mit GPS und N8-Farbdesign | baut in CI |

**Neu in v0.8.0: OpenN8** – OpenGD77 für Retevis RT3S und Baofeng DM-1701 im N8-Design, mit DMR, Freifunk-Sperre und
N8-Startbild. Der N8-CPS (Dart) flasht es direkt aus GitHub und setzt den Codec lokal aus der offiziellen TYT-MD-9600-Firmware
ein. Siehe [Anleitung, Abschnitt 16](docs/anleitung/de/README.md#16-openn8-für-dm-1701-und-rt3s) und [firmware/openn8](firmware/openn8/README.md).

**Neu in v0.7.0: der N8-CPS in Dart** für Windows, macOS, Linux und Android – Flasher und Kanal-Editor neu,
schnelleres Schreiben (nur geänderte Bereiche), eigenes Iconset. Siehe [Anleitung, Abschnitt 15](docs/anleitung/de/README.md#15-neuer-cps-in-dart-vorschau).

**Neu: N8-DMR-RTX.** Die eigene N8-Firmware auf OpenRTX-Basis kommt ohne OpenGD77-Code und ohne Hersteller-Codec aus
und bekommt den freien N8-Vocoder für DMR. Version 0.1 bringt Startgrafik im N8-Design, deutsche Menüs, ein flüssiges
S-Meter und die Freifunk-Sperre. Ab 0.2 auch für den **Retevis RT3S** mit GPS, ab 0.3 im N8-Glas-Design wie der CPS und mit Squelch im Hauptmenü. DMR und DMR-APRS
folgen. Details: [firmware/N8-DMR-RTX.md](firmware/N8-DMR-RTX.md).

![N8-DMR-RTX](docs/screenshots/n8-dmr-rtx-demo.gif) ![N8-DMR-RTX auf dem RT3S](docs/screenshots/n8-dmr-rtx-rt3s-demo.gif)

Seit Januar 2026 hat das OpenGD77-Team auch den Quellcode der STM32-Varianten (MD-UV380/RT3S, DM-1701/RT84)
veröffentlicht; darauf baut OpenN8 auf (siehe [UPSTREAM.md](UPSTREAM.md)). Daneben laufen diese Geräte weiter auch mit
[OpenRTX](firmware/OPENRTX.md). Der N8-CPS flasht sie ab v0.4.1 direkt über ihren
USB-DFU-Bootloader (`0483:df11`) – auch eine selbst besorgte OpenDM1701-Datei.

## Download

Fertige Firmware und den N8-CPS für Windows, macOS und Linux (x64/arm64) gibt es unter
[Releases](https://github.com/dhartmann1979/N8-OpenGD77/releases). Unter Linux kommt der CPS als Paket
`n8-opengd77-cps` auch über die [N8-Paketquelle](https://dhartmann1979.github.io/adn-frn-server/) (apt, dnf, pacman).

**Handbuch:** [docs/anleitung/de](docs/anleitung/de/README.md)

![N8 OpenGD77 CPS](docs/screenshots/cps-start.png)

## Der N8-CPS kann

- Firmware flashen (AMBE-Codec wird lokal aus der offiziellen Firmware eingesetzt).
- Codeplug lesen, bearbeiten und schreiben: Kanäle, Zonen, Kontakte, RX-Gruppen – gespeichert in einer SQLite-Datenbank.
- Einfache Startseite: Frequenzlisten, Talkgroups und DMR-IDs (FreeRadioID.net und Die N8schicht) mit einem Klick; alles Weitere im Expertenmodus.
- Kanaleditor mit Filtern, Sortierung und Mehrfachauswahl (Leistung, Art, Zeitschlitz, Colorcode, Zone für viele Kanäle auf einmal).
- Fertige Frequenzlisten (PMR446, Freenet, Simplex, DMR-Simplex, 2-m- und 70-cm-Relaisraster, Satelliten), eigene Listen, Bandplan.
- Relaislisten analog und digital: DMR von RadioID und FreeRadioID, FM und DMR von repeatermap.de (eigener Schlüssel), eigene CSV; Umkreissuche per Locator.
- Austausch: Kanäle als CSV, fremde Listen (z. B. CHIRP) einlesen, Codeplug für qdmr (Retevis RT3S, MD-UV380, AnyTone).
- DMR-IDs von FreeRadioID.net und RadioID.net laden und ins Gerät schreiben.
- **Freifunk-Modus:** senden nur auf PMR446 und Freenet mit höchstens 0,5 W, empfangen überall – auch in der Firmware fest verankert.

## Aufbau

```
firmware/opengd77/   OpenGD77-Quellcode (GPLv2), Stand open-ham/OpenGD77 @ b843c1f
firmware/opengd77-next/  OpenGD77 Stand 2023 (BSD-3 + nicht kommerziell), larsks/OpenGD77 @ 032641d
firmware/openrtx/    OpenRTX (GPLv3) als Submodul, v0.4.5
firmware/n8-dmr-rtx/ N8-DMR-RTX: eigene N8-Firmware (GPLv3) auf OpenRTX-Basis
firmware/build-n8-dmr-rtx.sh  Build, Tests und Herkunftsprüfung für N8-DMR-RTX
firmware/build.sh    Build-Skript für alle MK22-Geräte
firmware/build-openrtx.sh  Build für die STM32-Geräte
cps/                 N8-CPS (Rust/Tauri, SQLite)
tools/               Hilfswerkzeuge und Upstream-Referenzen
docs/                Benutzerhandbuch, Codec-Hinweise, Roadmap
```

## Firmware bauen

Voraussetzung: `arm-none-eabi-gcc` (z. B. `apt install gcc-arm-none-eabi libnewlib-arm-none-eabi`).

```sh
firmware/build.sh            # alle Geräte
firmware/build.sh GD77       # nur ein Gerät
LINE=next firmware/build.sh  # experimenteller Stand von 2023 (inkl. DM1801A)
```

Ergebnis: `dist/firmware/N8-OpenGD77-<Gerät>-nocodec.bin` bzw. `N8-OpenGD77-NEXT-<Gerät>-nocodec.bin`.

Das Image enthält **keinen AMBE-Codec**. Der Codec wird beim Flashen lokal aus der offiziellen
Hersteller-Firmware eingesetzt, siehe [docs/CODEC.md](docs/CODEC.md).

## Lizenz

GPLv2, siehe [LICENSE](LICENSE). Upstream versieht die Firmware zusätzlich mit dem Hinweis
„nur für Amateurfunk und Bildungszwecke, keine kommerzielle Nutzung“. `firmware/opengd77-next/` steht unter der
BSD-3-Lizenz der OpenGD77-Entwickler mit Zusatz „keine kommerzielle Nutzung“ ([LICENCE.txt](firmware/opengd77-next/LICENCE.txt)).
Details in [UPSTREAM.md](UPSTREAM.md).

## Releases

Jeder Push auf `main` baut Firmware und CPS. Steht in `VERSION` eine neue Versionsnummer, veröffentlicht
die CI automatisch ein GitHub-Release mit allen Dateien; die Notizen kommen aus `CHANGELOG.md`.
